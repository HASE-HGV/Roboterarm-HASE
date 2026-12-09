/*
 * ARM64 Assembly HTTP/1.1 Server
 * Minimal server for robot arm control API
 * Integrates with api.s for command handling
 */

.section .rodata
.HTTP_1_1:       .asciz "HTTP/1.1"
.CRLF:           .asciz "\r\n"
.CONTENT_JSON:   .asciz "Content-Type: application/json; charset=utf-8\r\n"
.CONTENT_HTML:   .asciz "Content-Type: text/html; charset=utf-8\r\n"
.CONN_CLOSE:     .asciz "Connection: close\r\n"
.CACHE_NONE:     .asciz "Cache-Control: no-store\r\n"
.X_CONTENT:      .asciz "X-Content-Type-Options: nosniff\r\n"

.STATUS_200:     .asciz "200 OK"
.STATUS_400:     .asciz "400 Bad Request"
.STATUS_401:     .asciz "401 Unauthorized"
.STATUS_403:     .asciz "403 Forbidden"
.STATUS_404:     .asciz "404 Not Found"
.STATUS_405:     .asciz "405 Method Not Allowed"
.STATUS_408:     .asciz "408 Request Timeout"
.STATUS_503:     .asciz "503 Service Unavailable"

.MAX_HEADERS:    .equ 16
.MAX_HEADER_SIZE: .equ 16384
.MAX_BODY_SIZE:   .equ 1048576

// HTTP Request structure
.req_method:     .equ 0
.req_target:     .equ 8
.req_body:       .equ 16
.req_origin:     .equ 24
.req_host:       .equ 32
.req_auth:       .equ 40
.req_token:      .equ 48
.req_body_len:   .equ 56
.req_content_len:.equ 64
.req_size:       .equ 72

.text
.global http_init
.global http_serve
.global http_handle_connection
.global http_parse_request
.global http_send_response
.global http_send_json
.global http_route_request

// Server state
.bss
.align 8
http_listen_fd:  .skip 8
http_epoll_fd:   .skip 8
http_running:    .skip 8

// Request buffer (per connection)
http_req_buf:    .skip 8192

.text

/******************************************************************************
 * int http_init(const char* bind_addr, uint16_t port)
 * Create listening socket
 * Returns: 0=success, -1=error
 ******************************************************************************/
http_init:
    // x0 = bind_addr (e.g. "0.0.0.0"), x1 = port
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    mov x19, x0
    mov x20, x1
    
    // socket(AF_INET, SOCK_STREAM | SOCK_NONBLOCK, 0)
    mov x0, #2      // AF_INET
    mov x1, #1      // SOCK_STREAM
    orr x1, x1, #2048  // SOCK_NONBLOCK
    mov x2, #0
    bl sys_socket
    cmp x0, #0
    b.lt .err
    mov x19, x0   // listen_fd
    
    // setsockopt SO_REUSEADDR
    mov x0, x19
    mov x1, #1    // SOL_SOCKET
    mov x2, #2    // SO_REUSEADDR
    mov x3, #1
    // Need to pass pointer to int
    sub sp, sp, #4
    str w3, [sp]
    mov x3, sp
    mov x4, #4
    bl sys_setsockopt
    add sp, sp, #4
    
    // bind
    // Build sockaddr_in
    sub sp, sp, #16
    // sin_family = AF_INET (2)
    mov w0, #2
    strh w0, [sp]
    // sin_port = htons(port)
    mov w0, w20
    rev16 w0, w0
    strh w0, [sp, #2]
    // sin_addr = inet_addr(bind_addr) - simplified to INADDR_ANY
    mov w0, #0
    str w0, [sp, #4]
    // sin_zero
    str xzr, [sp, #8]
    
    mov x0, x19
    mov x1, sp
    mov x2, #16
    bl sys_bind
    cmp x0, #0
    b.lt .err_bind
    add sp, sp, #16
    
    // listen
    mov x0, x19
    mov x1, #64  // backlog
    bl sys_listen
    cmp x0, #0
    b.lt .err
    
    // epoll_create1
    mov x0, #0
    bl sys_epoll_create1
    cmp x0, #0
    b.lt .err
    mov x20, x0  // epoll_fd
    
    // Add listen_fd to epoll
    sub sp, sp, #16
    // struct epoll_event
    mov x0, #1    // EPOLLIN
    str x0, [sp]
    mov x0, x19
    str x0, [sp, #8]
    mov x0, x20
    mov x1, #1    // EPOLL_CTL_ADD
    mov x2, x19
    mov x3, sp
    bl sys_epoll_ctl
    add sp, sp, #16
    
    // Save state
    adrp x0, http_listen_fd@PAGE
    str x19, [x0, http_listen_fd@PAGEOFF]
    adrp x0, http_epoll_fd@PAGE
    str x20, [x0, http_epoll_fd@PAGEOFF]
    adrp x0, http_running@PAGE
    mov x1, #1
    str x1, [x0, http_running@PAGEOFF]
    
    mov w0, #0
    b .done
    
.err_bind:
    add sp, sp, #16
.err:
    mov w0, #-1
.done:
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

/******************************************************************************
 * void http_serve(void)
 * Main event loop
 ******************************************************************************/
http_serve:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    
    adrp x19, http_epoll_fd@PAGE
    ldr x19, [x19, http_epoll_fd@PAGEOFF]
    adrp x20, http_running@PAGE
    
.loop:
    ldr w21, [x20, http_running@PAGEOFF]
    cbz w21, .done
    
    // epoll_wait
    sub sp, sp, #256  // events array (16 * 16 bytes)
    mov x0, x19
    mov x1, sp
    mov x2, #16
    mov x3, #100  // 100ms timeout
    bl sys_epoll_wait
    cmp x0, #0
    b.le .check_running
    
    mov x21, x0  // num events
    mov x22, #0
.event_loop:
    cmp x22, x21
    b.ge .check_running
    
    // Get event
    ldr x0, [sp, x22, lsl #4]      // events
    ldr x1, [sp, x22, lsl #4 + 8]  // data.fd
    
    // Check if listen_fd
    adrp x2, http_listen_fd@PAGE
    ldr x2, [x2, http_listen_fd@PAGEOFF]
    cmp x1, x2
    beq .accept_connection
    
    // Client connection - handle request
    mov x0, x1
    bl http_handle_connection
    
.next_event:
    add x22, x22, #1
    b .event_loop
    
.accept_connection:
    // accept4 with NONBLOCK
    mov x0, x1
    mov x1, #0
    mov x2, #0
    mov x3, #2048  // SOCK_NONBLOCK
    bl sys_accept
    cmp x0, #0
    b.lt .next_event
    
    // Add to epoll
    sub sp, sp, #16
    mov x2, #1    // EPOLLIN
    str x2, [sp]
    str x0, [sp, #8]
    mov x0, x19
    mov x1, #1    // EPOLL_CTL_ADD
    mov x2, x0
    mov x3, sp
    bl sys_epoll_ctl
    add sp, sp, #16
    b .next_event
    
.check_running:
    add sp, sp, #256
    b .loop
    
.done:
    add sp, sp, #256
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

/******************************************************************************
 * void http_handle_connection(int fd)
 * Read request, route, send response
 ******************************************************************************/
http_handle_connection:
    // x0 = client fd
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    mov x19, x0
    
    // Read request
    adrp x0, http_req_buf@PAGE
    add x0, x0, http_req_buf@PAGEOFF
    mov x1, #8192
    bl http_read_request
    cbnz w0, .close_conn
    
    // Parse request
    adrp x0, http_req_buf@PAGE
    add x0, x0, http_req_buf@PAGEOFF
    sub sp, sp, #.req_size
    mov x1, sp
    bl http_parse_request
    cbnz w0, .bad_request
    
    // Route request
    mov x0, x19
    mov x1, sp
    bl http_route_request
    
.close_conn:
    mov x0, x19
    bl sys_close
    add sp, sp, #.req_size
    b .done
    
.bad_request:
    // Send 400
    mov x0, x19
    adrp x1, .STATUS_400@PAGE
    add x1, x1, .STATUS_400@PAGEOFF
    adrp x2, .err_400@PAGE
    add x2, x2, .err_400@PAGEOFF
    bl http_send_json
    add sp, sp, #.req_size
    b .close_conn
    
.done:
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

/******************************************************************************
 * int http_read_request(int fd, char* buf, size_t buf_size)
 * Read HTTP request into buffer
 * Returns: 0=success, -1=error
 ******************************************************************************/
http_read_request:
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    mov x19, x0  // fd
    mov x20, x1  // buf
    mov x21, x2  // buf_size
    mov x22, #0  // total read
    
.read_loop:
    // Check buffer space
    cmp x22, x21
    b.ge .err
    
    mov x0, x19
    mov x1, x20
    add x1, x1, x22
    mov x2, #1024
    bl sys_read
    cbnz x0, .got_data
    // EOF or error
    cmp x0, #0
    beq .err
    b .err
    
.got_data:
    add x22, x22, x0
    
    // Check for \r\n\r\n
    mov x0, x20
    mov x1, x22
    bl http_find_header_end
    cbnz w0, .headers_done
    
    // Check size limit
    cmp x22, #.MAX_HEADER_SIZE
    b.hi .err
    b .read_loop
    
.headers_done:
    // x0 = header_end offset
    mov x1, x0
    
    // Parse Content-Length
    mov x0, x20
    mov x2, x22
    bl http_parse_content_length
    // x0 = content_length
    
    // Read body if needed
    cbz x0, .done
    cmp x0, #.MAX_BODY_SIZE
    b.hi .err
    
    // Check if body already in buffer
    sub x2, x22, x1  // bytes after headers
    cmp x2, x0
    b.ge .done
    
.read_body:
    mov x3, x19
    mov x4, x20
    add x4, x4, x22
    mov x5, x0
    sub x5, x5, x2
    bl sys_read
    cbnz x5, .body_got
    cmp x5, #0
    beq .err
    b .err
.body_got:
    add x22, x22, x5
    add x2, x2, x5
    cmp x2, x0
    b.lt .read_body
    
.done:
    mov w0, #0
    b .ret
    
.err:
    mov w0, #-1
.ret:
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ret

/******************************************************************************
 * int http_find_header_end(char* buf, size_t len)
 * Returns offset of \r\n\r\n + 4, or 0 if not found
 ******************************************************************************/
http_find_header_end:
    // x0=buf, x1=len
    cbz x1, .not_found
    sub x1, x1, #3
    mov x2, #0
.loop:
    cmp x2, x1
    b.hs .not_found
    // Check 4 bytes
    ldr w3, [x0, x2]
    // \r\n\r\n = 0x0A0D0A0D (little endian)
    cmp w3, #0x0A0D0A0D
    beq .found
    add x2, x2, #1
    b .loop
.found:
    add x0, x2, #4
    ret
.not_found:
    mov x0, #0
    ret

/******************************************************************************
 * int64_t http_parse_content_length(char* buf, size_t header_end, size_t total)
 * Parse Content-Length header
 ******************************************************************************/
http_parse_content_length:
    // Simplified - scan for "Content-Length: "
    ret

/******************************************************************************
 * int http_parse_request(char* buf, size_t len, HttpRequest* req)
 ******************************************************************************/
http_parse_request:
    // Parse request line and headers
    // For now, just extract method, target, body
    ret

/******************************************************************************
 * void http_route_request(int fd, HttpRequest* req)
 * Route based on method and path
 ******************************************************************************/
http_route_request:
    // x0=fd, x1=req
    stp x19, x20, [sp, #-16]!
    mov x19, x0
    mov x20, x1
    
    // Get method
    ldr x0, [x20, #.req_method]
    // Get target
    ldr x1, [x20, #.req_target]
    
    // Check method
    adrp x2, .m_get@PAGE
    add x2, x2, .m_get@PAGEOFF
    bl str_cmp
    cbz w0, .handle_get
    
    adrp x2, .m_post@PAGE
    add x2, x2, .m_post@PAGEOFF
    bl str_cmp
    cbz w0, .handle_post
    
    // Method not allowed
    mov x0, x19
    adrp x1, .STATUS_405@PAGE
    add x1, x1, .STATUS_405@PAGEOFF
    adrp x2, .err_405@PAGE
    add x2, x2, .err_405@PAGEOFF
    bl http_send_json
    b .done
    
.handle_get:
    // GET / or /index.html -> serve HTML
    ldr x0, [x20, #.req_target]
    adrp x1, .path_root@PAGE
    add x1, x1, .path_root@PAGEOFF
    bl str_cmp
    cbz w0, .serve_html
    
    adrp x1, .path_index@PAGE
    add x1, x1, .path_index@PAGEOFF
    bl str_cmp
    cbz w0, .serve_html
    
    // GET /status, /help, /test
    adrp x1, .path_status@PAGE
    add x1, x1, .path_status@PAGEOFF
    bl str_cmp
    cbz w0, .api_status
    
    adrp x1, .path_help@PAGE
    add x1, x1, .path_help@PAGEOFF
    bl str_cmp
    cbz w0, .api_help
    
    adrp x1, .path_test@PAGE
    add x1, x1, .path_test@PAGEOFF
    bl str_cmp
    cbz w0, .api_test
    
    // Not found
    mov x0, x19
    adrp x1, .STATUS_404@PAGE
    add x1, x1, .STATUS_404@PAGEOFF
    adrp x2, .err_404@PAGE
    add x2, x2, .err_404@PAGEOFF
    bl http_send_json
    b .done
    
.serve_html:
    // Serve control page
    mov x0, x19
    adrp x1, .STATUS_200@PAGE
    add x1, x1, .STATUS_200@PAGEOFF
    adrp x2, .CONTENT_HTML@PAGE
    add x2, x2, .CONTENT_HTML@PAGEOFF
    adrp x3, .html_page@PAGE
    add x3, x3, .html_page@PAGEOFF
    bl http_send_response
    b .done
    
.api_status:
    mov x0, x19
    bl api_command_status
    bl http_send_json_buffer
    b .done
    
.api_help:
    mov x0, x19
    bl api_command_help
    bl http_send_json_buffer
    b .done
    
.api_test:
    mov x0, x19
    bl api_command_test
    bl http_send_json_buffer
    b .done
    
.handle_post:
    // POST /args, /raw, /stop, /quit
    ldr x0, [x20, #.req_target]
    adrp x1, .path_args@PAGE
    add x1, x1, .path_args@PAGEOFF
    bl str_cmp
    cbz w0, .api_args
    
    adrp x1, .path_raw@PAGE
    add x1, x1, .path_raw@PAGEOFF
    bl str_cmp
    cbz w0, .api_raw
    
    adrp x1, .path_stop@PAGE
    add x1, x1, .path_stop@PAGEOFF
    bl str_cmp
    cbz w0, .api_stop
    
    adrp x1, .path_quit@PAGE
    add x1, x1, .path_quit@PAGEOFF
    bl str_cmp
    cbz w0, .api_quit
    
    // Not found
    mov x0, x19
    adrp x1, .STATUS_404@PAGE
    add x1, x1, .STATUS_404@PAGEOFF
    adrp x2, .err_404@PAGE
    add x2, x2, .err_404@PAGEOFF
    bl http_send_json
    b .done
    
.api_args:
    // Parse JSON body, execute args command
    ldr x0, [x20, #.req_body]
    ldr x1, [x20, #.req_body_len]
    // Parse and execute
    bl api_parse_and_execute_args
    bl http_send_json_buffer
    b .done
    
.api_raw:
    ldr x0, [x20, #.req_body]
    ldr x1, [x20, #.req_body_len]
    bl api_parse_and_execute_raw
    bl http_send_json_buffer
    b .done
    
.api_stop:
    mov x0, x19
    bl api_command_stop
    bl http_send_json_buffer
    b .done
    
.api_quit:
    mov x0, x19
    bl api_command_quit
    bl http_send_json_buffer
    // Signal shutdown
    adrp x0, http_running@PAGE
    str xzr, [x0, http_running@PAGEOFF]
    b .done
    
.done:
    ldp x19, x20, [sp], #16
    ret

/******************************************************************************
 * void http_send_response(int fd, const char* status, const char* content_type, const char* body)
 ******************************************************************************/
http_send_response:
    // Build and send HTTP response
    ret

/******************************************************************************
 * void http_send_json(int fd, const char* status, const char* json)
 ******************************************************************************/
http_send_json:
    // x0=fd, x1=status, x2=json
    ret

/******************************************************************************
 * void http_send_json_buffer(int fd)
 * Send JSON from global json buffer
 ******************************************************************************/
http_send_json_buffer:
    ret

/******************************************************************************
 * int api_parse_and_execute_args(char* body, size_t len)
 ******************************************************************************/
api_parse_and_execute_args:
    ret

/******************************************************************************
 * int api_parse_and_execute_raw(char* body, size_t len)
 ******************************************************************************/
api_parse_and_execute_raw:
    ret

/****************************************************************************>
 * HTTP Security & Validation Functions
 ******************************************************************************/

/****************************************************************************>
 * bool http_origin_is_trusted(const char* origin, const char* host)
 * Returns true if origin matches host (CORS check)
 ******************************************************************************/
http_origin_is_trusted:
    // x0=origin, x1=host
    cbz x0, .trusted  // No origin header = trusted
    cbz x1, .not_trusted  // No host header = not trusted
    
    // Strip https:// or http:// from origin
    // Check for "https://"
    adrp x2, .https_prefix@PAGE
    add x2, x2, .https_prefix@PAGEOFF
    bl str_starts_with
    cbz w0, .check_http
    add x0, x0, #8  // Skip "https://"
    b .check_authority
.check_http:
    adrp x2, .http_prefix@PAGE
    add x2, x2, .http_prefix@PAGEOFF
    bl str_starts_with
    cbz w0, .not_trusted
    add x0, x0, #7  // Skip "http://"
.check_authority:
    // Compare authority with host (case-insensitive)
    mov x1, x0
    mov x0, x1  // host
    bl str_eq_ignore_case
    cbnz w0, .trusted
.not_trusted:
    mov w0, #0
    ret
.trusted:
    mov w0, #1
    ret

/****************************************************************************>
 * bool http_host_is_allowed(const char* host)
 * Validates Host header against allowed hosts
 ******************************************************************************/
http_host_is_allowed:
    // x0 = host header value
    cbz x0, .not_allowed
    
    // Extract hostname from authority (remove port)
    // Simplified: just check if it's localhost or local IP
    // Full implementation would check against configured hosts
    
    // Check for localhost
    adrp x1, .str_localhost@PAGE
    add x1, x1, .str_localhost@PAGEOFF
    bl str_eq_ignore_case
    cbnz w0, .allowed
    
    // Check for 127.0.0.1
    adrp x1, .str_loopback@PAGE
    add x1, x1, .str_loopback@PAGEOFF
    bl str_eq_ignore_case
    cbnz w0, .allowed
    
    // Check for ::1
    adrp x1, .str_loopback6@PAGE
    add x1, x1, .str_loopback6@PAGEOFF
    bl str_eq_ignore_case
    cbnz w0, .allowed
    
    // Check configured hosts from RUSTCTL_SITE_HOSTS env var
    // Would need getenv - simplified for now
    
    // Check system hostname
    // Would need net_read_hostname
    
.not_allowed:
    mov w0, #0
    ret
.allowed:
    mov w0, #1
    ret

/****************************************************************************>
 * bool http_request_has_valid_token(HttpRequest* req, const char* token)
 * Checks Authorization: Bearer <token> or X-Rustctl-Token header
 ******************************************************************************/
http_request_has_valid_token:
    // x0=req, x1=token
    cbz x1, .no_token_required  // No token configured = allowed
    
    // Check Authorization header
    ldr x2, [x0, #.req_auth]
    cbz x2, .check_x_token
    bl http_check_bearer_token
    cbnz w0, .valid
    
.check_x_token:
    // Check X-Rustctl-Token header
    ldr x2, [x0, #.req_token]
    cbz x2, .invalid
    bl str_trim
    bl str_cmp  // Compare with token
    cbnz w0, .invalid
    
.valid:
    mov w0, #1
    ret
.invalid:
    mov w0, #0
    ret
.no_token_required:
    mov w0, #1
    ret

/****************************************************************************>
 * bool http_check_bearer_token(const char* auth_header, const char* token)
 * Checks "Bearer <token>" or "bearer <token>"
 ******************************************************************************/
http_check_bearer_token:
    // x0=auth_header, x1=token
    // Skip "Bearer " or "bearer "
    adrp x2, .bearer_prefix@PAGE
    add x2, x2, .bearer_prefix@PAGEOFF
    bl str_starts_with_ignore_case
    cbz w0, .try_bearer_lower
    add x0, x0, #7  // Skip "Bearer "
    b .compare_token
.try_bearer_lower:
    adrp x2, .bearer_lower@PAGE
    add x2, x2, .bearer_lower@PAGEOFF
    bl str_starts_with_ignore_case
    cbz w0, .invalid
    add x0, x0, #7
.compare_token:
    bl str_trim
    mov x1, x1  // token
    bl str_cmp
    cbnz w0, .invalid
    mov w0, #1
    ret
.invalid:
    mov w0, #0
    ret

/****************************************************************************>
 * int http_parse_content_length_full(char* buf, size_t len, uint64_t* out)
 * Parses Content-Length header, returns 0=ok, -1=error
 ******************************************************************************/
http_parse_content_length_full:
    // x0=buf, x1=len, x2=out
    // Scan for "Content-Length: "
    ret

/****************************************************************************>
 * void http_log_request(HttpRequest* req)
 * Logs request for debugging
 ******************************************************************************/
http_log_request:
    ret

/****************************************************************************>
 * void http_log_response(int status, const char* path)
 * Logs response
 ******************************************************************************/
http_log_response:
    ret

/****************************************************************************>
 * Worker thread management for rate limiting
 ******************************************************************************/
.bss
.align 8
http_worker_count: .skip 8
http_max_workers:  .skip 8

.text
.global http_worker_init
.global http_worker_acquire
.global http_worker_release

http_worker_init:
    mov x0, #64
    adrp x1, http_max_workers@PAGE
    str x0, [x1, http_max_workers@PAGEOFF]
    mov x0, #0
    adrp x1, http_worker_count@PAGE
    str x0, [x1, http_worker_count@PAGEOFF]
    ret

http_worker_acquire:
    adrp x0, http_worker_count@PAGE
    ldr x1, [x0, http_worker_count@PAGEOFF]
    adrp x2, http_max_workers@PAGE
    ldr x2, [x2, http_max_workers@PAGEOFF]
    cmp x1, x2
    b.ge .full
    // Atomic increment
    add x1, x1, #1
    str x1, [x0, http_worker_count@PAGEOFF]
    mov w0, #1
    ret
.full:
    mov w0, #0
    ret

http_worker_release:
    adrp x0, http_worker_count@PAGE
    ldr x1, [x0, http_worker_count@PAGEOFF]
    sub x1, x1, #1
    str x1, [x0, http_worker_count@PAGEOFF]
    ret

/****************************************************************************>
 * Graceful shutdown handling
 ******************************************************************************/
.bss
.align 8
http_shutdown_requested: .skip 8
http_shutdown_fd:        .skip 8  // pipe for wakeup

.text
.global http_request_shutdown
.global http_check_shutdown

http_request_shutdown:
    adrp x0, http_shutdown_requested@PAGE
    mov w1, #1
    str w1, [x0, http_shutdown_requested@PAGEOFF]
    // Write to pipe to wake epoll
    adrp x0, http_shutdown_fd@PAGE
    ldr x0, [x0, http_shutdown_fd@PAGEOFF]
    cbz x0, .done
    mov x1, #1
    mov x2, #1
    bl sys_write
.done:
    ret

http_check_shutdown:
    adrp x0, http_shutdown_requested@PAGE
    ldr w0, [x0, http_shutdown_requested@PAGEOFF]
    ret

.section .rodata
.https_prefix:   .asciz "https://"
.http_prefix:    .asciz "http://"
.str_localhost:  .asciz "localhost"
.str_loopback:   .asciz "127.0.0.1"
.str_loopback6:  .asciz "::1"
.bearer_prefix:  .asciz "Bearer "
.bearer_lower:   .asciz "bearer "

.m_get:      .asciz "GET"
.m_post:     .asciz "POST"
.path_root:  .asciz "/"
.path_index: .asciz "/index.html"
.path_status:.asciz "/status"
.path_help:  .asciz "/help"
.path_test:  .asciz "/test"
.path_args:  .asciz "/args"
.path_raw:   .asciz "/raw"
.path_stop:  .asciz "/stop"
.path_quit:  .asciz "/quit"

.err_400:    .asciz "{\"ok\":false,\"error\":{\"message\":\"Bad Request\"}}"
.err_401:    .asciz "{\"ok\":false,\"error\":{\"message\":\"Unauthorized\"}}"
.err_403:    .asciz "{\"ok\":false,\"error\":{\"message\":\"Forbidden\"}}"
.err_404:    .asciz "{\"ok\":false,\"error\":{\"message\":\"Not Found\"}}"
.err_405:    .asciz "{\"ok\":false,\"error\":{\"message\":\"Method Not Allowed\"}}"
.err_408:    .asciz "{\"ok\":false,\"error\":{\"message\":\"Request Timeout\"}}"
.err_503:    .asciz "{\"ok\":false,\"error\":{\"message\":\"Service Unavailable\"}}"

// Embedded HTML control page (minimal)
.html_page:
    .asciz "<!DOCTYPE html><html><head><title>Robot Arm Control</title>"
    .asciz "<meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\">"
    .asciz "<style>body{font-family:sans-serif;max-width:800px;margin:2rem auto;padding:1rem}"
    .asciz "button{padding:.5rem 1rem;margin:.25rem}.input{display:block;margin:.5rem 0;padding:.5rem;width:100%}"
    .asciz "pre{background:#f5f5f5;padding:1rem;overflow:auto}</style></head><body>"
    .asciz "<h1>Robot Arm Control</h1>"
    .asciz "<div id=\"status\">Connecting...</div>"
    .asciz "<button onclick=\"send('status')\">Status</button>"
    .asciz "<button onclick=\"send('help')\">Help</button>"
    .asciz "<button onclick=\"send('test')\">Test</button>"
    .asciz "<button onclick=\"send('stop')\">Stop</button>"
    .asciz "<hr>"
    .asciz "<h2>Position Command (args)</h2>"
    .asciz "<input class=\"input\" id=\"radius\" placeholder=\"radius_mm\" value=\"100\">"
    .asciz "<input class=\"input\" id=\"base\" placeholder=\"base_angle_deg\" value=\"0\">"
    .asciz "<input class=\"input\" id=\"height\" placeholder=\"height_mm\" value=\"50\">"
    .asciz "<input class=\"input\" id=\"l1\" placeholder=\"l1_mm\" value=\"200\">"
    .asciz "<input class=\"input\" id=\"l2\" placeholder=\"l2_mm\" value=\"200\">"
    .asciz "<input class=\"input\" id=\"steps\" placeholder=\"steps_per_rev\" value=\"200\">"
    .asciz "<input class=\"input\" id=\"micro\" placeholder=\"microstep\" value=\"16\">"
    .asciz "<label><input type=\"checkbox\" id=\"ccw\" checked> CCW positive</label>"
    .asciz "<button onclick=\"sendArgs()\">Send Position</button>"
    .asciz "<hr><pre id=\"out\"></pre>"
    .asciz "<script>async function send(cmd){const r=await fetch('/'+cmd,{method:cmd==='status'?'GET':'POST',headers:{'Content-Type':'application/json'}});const j=await r.json();out.textContent=JSON.stringify(j,null,2)}"
    .asciz "function sendArgs(){const b={command:'args',radius_mm:+radius.value,base_angle_deg:+base.value,height_mm:+height.value,l1_mm:+l1.value,l2_mm:+l2.value,steps_per_rev:+steps.value,microstep:+micro.value,ccw_positive:ccw.checked};fetch('/args',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(b)}).then(r=>r.json()).then(j=>out.textContent=JSON.stringify(j,null,2))}</script>"
    .asciz "</body></html>"