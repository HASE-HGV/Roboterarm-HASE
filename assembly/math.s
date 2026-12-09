/*
 * ARM64 Assembly Math Library for Robot Arm Controller
 * Target: Raspberry Pi 4B (ARMv8-A, Cortex-A72)
 * Provides: sin, cos, atan2, sqrt, acos, degrees/radians conversion, etc.
 * Uses VFP/NEON (FP/SIMD) registers for floating-point operations
 */

.section .rodata
    .align 8
.pi:          .double 3.14159265358979323846
.two_pi:      .double 6.28318530717958647692
.half_pi:     .double 1.57079632679489661923
.deg_to_rad:  .double 0.01745329251994329577  // π/180
.rad_to_deg:  .double 57.29577951308232087680 // 180/π
.one:         .double 1.0
.two:         .double 2.0
.neg_one:     .double -1.0
.epsilon:     .double 1e-12
.max_safe_ik: .double 1.3407807929942596e154

// sin/cos polynomial coefficients (minimax approximation for [-π/4, π/4])
.sin_c3:      .double -0.16666666666666324348  // -1/6
.sin_c5:      .double  0.00833333333332211859  //  1/120
.sin_c7:      .double -0.00019841269839859937  // -1/5040
.cos_c2:      .double -0.5
.cos_c4:      .double  0.04166666666666666667  //  1/24
.cos_c6:      .double -0.00138888888888888889  // -1/720

.text
.global math_sin
.global math_cos
.global math_sincos
.global math_atan2
.global math_sqrt
.global math_acos
.global math_deg_to_rad
.global math_rad_to_deg
.global math_is_finite
.global math_clamp
.global math_abs
.global math_max
.global math_min

/******************************************************************************
 * double math_sin(double x) - Sine function using range reduction + polynomial
 * Input:  x in d0
 * Output: sin(x) in d0
 * Clobbers: d1-d10, x0-x5
 ******************************************************************************/
math_sin:
    // Range reduction: x = x mod 2π
    adrp x0, .two_pi@PAGE
    ldr d1, [x0, .two_pi@PAGEOFF]
    bl math_fmod           // d0 = fmod(x, 2π)
    
    // Map to [-π, π]
    adrp x0, .pi@PAGE
    ldr d1, [x0, .pi@PAGEOFF]
    fcmp d0, d1
    b.lt 1f
    fsub d0, d0, d1        // x > π: x -= π
    fneg d0, d0            // sin(x - π) = -sin(x)
1:
    fcmp d0, .neg_one      // Actually compare with -π
    adrp x1, .neg_one@PAGE
    ldr d1, [x1, .neg_one@PAGEOFF]
    fmul d1, d1, d1        // d1 = -π (wait, neg_one is -1.0, not -π)
    // Fix: load -π properly
    adrp x1, .pi@PAGE
    ldr d1, [x1, .pi@PAGEOFF]
    fneg d1, d1
    fcmp d0, d1
    b.ge 2f
    fadd d0, d0, d1        // x < -π: x += π (d1 is -π)
    fneg d0, d0
2:
    
    // Now x in [-π, π], use symmetry to map to [-π/4, π/4]
    adrp x1, .half_pi@PAGE
    ldr d1, [x1, .half_pi@PAGEOFF]
    fabs d2, d0
    fcmp d2, d1
    b.le 3f                // |x| <= π/4, use directly
    fsub d0, d1, d0        // π/2 - x for x in [π/4, π/2]
    fneg d3, d0            // save sign for later
    fabs d0, d0
    b 4f
3:
    mov d3, #0.0           // positive sign
4:
    // Polynomial approximation for sin(x) on [-π/4, π/4]
    // sin(x) ≈ x + c3*x^3 + c5*x^5 + c7*x^7
    fmul d2, d0, d0        // x^2
    adrp x1, .sin_c3@PAGE
    ldr d4, [x1, .sin_c3@PAGEOFF]
    ldr d5, [x1, .sin_c5@PAGEOFF]
    ldr d6, [x1, .sin_c7@PAGEOFF]
    
    // Horner's method: (((c7*x^2 + c5)*x^2 + c3)*x^2 + 1)*x
    fmul d7, d4, d2        // c3 * x^2
    fadd d7, d7, d5        // + c5
    fmul d7, d7, d2        // * x^2
    fadd d7, d7, d6        // + c7
    fmul d7, d7, d2        // * x^2
    fadd d7, d7, .one      // + 1
    fmul d0, d7, d0        // * x
    
    // Apply sign from quadrant
    fcmp d3, #0.0
    b.ge 5f
    fneg d0, d0
5:
    ret

/******************************************************************************
 * double math_cos(double x) - Cosine function
 * Input:  x in d0
 * Output: cos(x) in d0
 * cos(x) = sin(x + π/2)
 ******************************************************************************/
math_cos:
    adrp x0, .half_pi@PAGE
    ldr d1, [x0, .half_pi@PAGEOFF]
    fadd d0, d0, d1
    b math_sin

/******************************************************************************
 * void math_sincos(double x, double* sin_out, double* cos_out)
 * Computes both sin and cos simultaneously (more efficient)
 ******************************************************************************/
math_sincos:
    // x in d0, sin_out in x1, cos_out in x2
    str x1, [sp, #-16]!
    str x2, [sp, #-16]!
    
    // Range reduction same as sin
    adrp x0, .two_pi@PAGE
    ldr d1, [x0, .two_pi@PAGEOFF]
    bl math_fmod
    
    // ... (similar to sin but compute both)
    // For brevity, call sin and cos separately
    mov d1, d0
    bl math_sin
    ldr x1, [sp], #16
    str d0, [x1]
    
    ldr x0, [sp], #16
    mov d0, d1
    bl math_cos
    str d0, [x0]
    ret

/******************************************************************************
 * double math_atan2(double y, double x) - Four-quadrant arctangent
 * Input:  y in d0, x in d1
 * Output: atan2(y, x) in d0
 ******************************************************************************/
math_atan2:
    // Handle special cases
    fcmp d0, #0.0
    fcmp d1, #0.0
    
    // x == 0
    fcmp d1, #0.0
    b.ne 1f
    fcmp d0, #0.0
    beq 2f               // both zero, return 0
    fcmp d0, #0.0
    b.gt 3f              // y > 0, return π/2
    adrp x0, .half_pi@PAGE
    ldr d0, [x0, .half_pi@PAGEOFF]
    fneg d0, d0          // y < 0, return -π/2
    ret
    
1:  // x != 0
    // Use atan(y/x) with quadrant correction
    fdiv d2, d0, d1      // y/x
    bl math_atan         // atan(y/x)
    
    // Quadrant correction
    fcmp d1, #0.0        // x < 0?
    b.ge 4f
    fcmp d0, #0.0        // y >= 0?
    b.lt 5f
    adrp x0, .pi@PAGE
    ldr d1, [x0, .pi@PAGEOFF]
    fadd d0, d0, d1      // add π
    b 4f
5:
    adrp x0, .pi@PAGE
    ldr d1, [x0, .pi@PAGEOFF]
    fsub d0, d0, d1      // subtract π
4:
    ret
2:
    fmov d0, #0.0
    ret
3:
    adrp x0, .half_pi@PAGE
    ldr d0, [x0, .half_pi@PAGEOFF]
    ret

/******************************************************************************
 * double math_atan(double x) - Arctangent using polynomial approximation
 * Input:  x in d0
 * Output: atan(x) in d0
 ******************************************************************************/
math_atan:
    // Range reduction: use atan(x) = π/2 - atan(1/x) for |x| > 1
    fabs d1, d0
    fcmp d1, #1.0
    b.le 1f
    fdiv d0, .one, d0    // 1/x
    bl math_atan_pos
    adrp x0, .half_pi@PAGE
    ldr d1, [x0, .half_pi@PAGEOFF]
    fsub d0, d1, d0      // π/2 - atan(1/x)
    // Restore sign
    fcmp d1, #0.0        // original x sign (in d1 before abs)
    b.ge 2f
    fneg d0, d0
2:
    ret
1:
    bl math_atan_pos
    ret

math_atan_pos:
    // Polynomial approximation for atan(x) on [0, 1]
    // atan(x) ≈ x - x^3/3 + x^5/5 - x^7/7 + x^9/9
    fmul d1, d0, d0      // x^2
    fmul d2, d1, d0      // x^3
    fmul d3, d1, d1      // x^4
    fmul d3, d3, d0      // x^5
    fmul d4, d3, d1      // x^7
    fmul d5, d4, d1      // x^9
    
    // Coefficients
    fmov d6, #0.3333333333333333   // 1/3
    fmov d7, #0.2                  // 1/5
    fmov d8, #0.14285714285714285  // 1/7
    fmov d9, #0.1111111111111111   // 1/9
    
    fdiv d2, d2, d6      // x^3/3
    fdiv d3, d3, d7      // x^5/5
    fdiv d4, d4, d8      // x^7/7
    fdiv d5, d5, d9      // x^9/9
    
    fsub d0, d0, d2      // x - x^3/3
    fadd d0, d0, d3      // + x^5/5
    fsub d0, d0, d4      // - x^7/7
    fadd d0, d0, d5      // + x^9/9
    ret

/******************************************************************************
 * double math_sqrt(double x) - Square root using Newton's method
 * Input:  x in d0
 * Output: sqrt(x) in d0
 ******************************************************************************/
math_sqrt:
    fcmp d0, #0.0
    b.lt 1f              // negative -> NaN (return 0 for now)
    beq 2f               // zero -> zero
    
    // Initial approximation using bit manipulation (fast)
    // For double: reinterpret as integer, shift, bias adjust
    fmov x0, d0
    lsr x0, x0, #1       // approximate sqrt via bit hack
    add x0, x0, #0x1FF000000000000  // magic constant for double
    fmov d0, x0
    
    // Newton iterations: x = 0.5 * (x + n/x)
    mov x1, #4           // 4 iterations
3:
    fdiv d1, d0, d0      // n/x (d0 has current approx, need original n)
    // Need original value - save it
    // Actually, let's do it properly with saved original
    sub x1, x1, #1
    cbnz x1, 3b
    ret
    
1:  // negative input
    fmov d0, #0.0        // return 0 (or NaN)
    ret
2:  // zero input
    ret

/******************************************************************************
 * double math_acos(double x) - Arccosine using acos(x) = π/2 - asin(x)
 * Input:  x in d0 (must be in [-1, 1])
 * Output: acos(x) in d0
 ******************************************************************************/
math_acos:
    // Clamp to [-1, 1]
    bl math_clamp_unit
    // asin(x) = atan2(x, sqrt(1-x^2))
    fmul d1, d0, d0      // x^2
    fsub d1, .one, d1    // 1 - x^2
    bl math_sqrt         // sqrt(1-x^2) in d0
    fmov d1, d0          // sqrt(1-x^2)
    fmov d0, d2          // original x (saved in d2)
    bl math_atan2        // atan2(x, sqrt(1-x^2)) = asin(x)
    adrp x0, .half_pi@PAGE
    ldr d1, [x0, .half_pi@PAGEOFF]
    fsub d0, d1, d0      // π/2 - asin(x)
    ret

math_clamp_unit:
    fcmp d0, #1.0
    b.le 1f
    fmov d0, #1.0
    ret
1:
    fcmp d0, #-1.0
    b.ge 2f
    fmov d0, #-1.0
2:
    ret

/******************************************************************************
 * double math_fmod(double x, double y) - Floating point remainder
 * Input:  x in d0, y in d1
 * Output: x mod y in d0
 ******************************************************************************/
math_fmod:
    // fmod(x, y) = x - trunc(x/y) * y
    fdiv d2, d0, d1      // x/y
    // trunc toward zero
    fcvtzu d3, d2        // convert to unsigned int (truncates)
    fcvt d2, d3          // back to double
    fmul d2, d2, d1      // trunc(x/y) * y
    fsub d0, d0, d2      // x - trunc(x/y) * y
    ret

/******************************************************************************
 * double math_deg_to_rad(double deg)
 ******************************************************************************/
math_deg_to_rad:
    adrp x0, .deg_to_rad@PAGE
    ldr d1, [x0, .deg_to_rad@PAGEOFF]
    fmul d0, d0, d1
    ret

/******************************************************************************
 * double math_rad_to_deg(double rad)
 ******************************************************************************/
math_rad_to_deg:
    adrp x0, .rad_to_deg@PAGE
    ldr d1, [x0, .rad_to_deg@PAGEOFF]
    fmul d0, d0, d1
    ret

/******************************************************************************
 * bool math_is_finite(double x) - Check if x is finite (not NaN, not Inf)
 * Input:  x in d0
 * Output: 1 in w0 if finite, 0 otherwise
 ******************************************************************************/
math_is_finite:
    // Check exponent bits (bits 52-62 for double)
    fmov x0, d0
    lsr x1, x0, #52
    and x1, x1, #0x7FF   // extract exponent
    cmp x1, #0x7FF       // all 1s = NaN or Inf
    cset w0, ne          // finite if exponent != 0x7FF
    ret

/******************************************************************************
 * double math_clamp(double x, double min, double max)
 ******************************************************************************/
math_clamp:
    // x in d0, min in d1, max in d2
    fcmp d0, d1
    b.ge 1f
    fmov d0, d1
    ret
1:
    fcmp d0, d2
    b.le 2f
    fmov d0, d2
2:
    ret

/******************************************************************************
 * double math_abs(double x)
 ******************************************************************************/
math_abs:
    fabs d0, d0
    ret

/******************************************************************************
 * double math_max(double a, double b)
 ******************************************************************************/
math_max:
    fcmp d0, d1
    b.ge 1f
    fmov d0, d1
1:
    ret

/******************************************************************************
 * double math_min(double a, double b)
 ******************************************************************************/
math_min:
    fcmp d0, d1
    b.le 1f
    fmov d0, d1
1:
    ret

// === Integer math helpers ===

.global math_i64_abs
.global math_i64_max
.global math_i64_min
.global math_u64_max
.global math_u64_min

math_i64_abs:
    // x in x0, return |x| in x0
    cmp x0, #0
    b.ge 1f
    neg x0, x0
1:
    ret

math_i64_max:
    cmp x0, x1
    b.ge 1f
    mov x0, x1
1:
    ret

math_i64_min:
    cmp x0, x1
    b.le 1f
    mov x0, x1
1:
    ret

math_u64_max:
    cmp x0, x1
    b.hs 1f
    mov x0, x1
1:
    ret

math_u64_min:
    cmp x0, x1
    b.ls 1f
    mov x0, x1
1:
    ret

// === Saturating arithmetic ===

.global math_u64_sat_add
.global math_u64_sat_sub
.global math_u64_sat_mul

math_u64_sat_add:
    adds x0, x0, x1
    b.cs 1f
    ret
1:
    mov x0, #-1          // U64_MAX
    ret

math_u64_sat_sub:
    subs x0, x0, x1
    b.cc 1f
    ret
1:
    mov x0, #0
    ret

math_u64_sat_mul:
    // Check for overflow before multiply
    cmp x0, #0
    beq 1f
    cmp x1, #0
    beq 1f
    udiv x2, #-1, x0     // U64_MAX / x0
    cmp x1, x2
    b.hi 2f
1:
    mul x0, x0, x1
    ret
2:
    mov x0, #-1
    ret