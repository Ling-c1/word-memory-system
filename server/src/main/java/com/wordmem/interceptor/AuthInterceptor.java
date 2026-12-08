package com.wordmem.interceptor;

import com.wordmem.util.JwtUtil;
import com.wordmem.util.UserContext;
import io.jsonwebtoken.Claims;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import org.springframework.web.servlet.HandlerInterceptor;

/**
 * 登录鉴权拦截器：
 * 1. 校验 Authorization: Bearer <token>
 * 2. 管理端接口（/api/admin/**）必须 role = ADMIN，普通用户无法进入后台
 */
@Component
@RequiredArgsConstructor
public class AuthInterceptor implements HandlerInterceptor {

    private final JwtUtil jwtUtil;

    @Override
    public boolean preHandle(HttpServletRequest request, HttpServletResponse response, Object handler) throws Exception {
        // 预检请求直接放行
        if ("OPTIONS".equalsIgnoreCase(request.getMethod())) {
            return true;
        }
        String path = request.getRequestURI();
        // 登录注册、开发环境验证码接口放行
        if (path.startsWith("/api/auth/")) {
            return true;
        }

        String auth = request.getHeader("Authorization");
        if (auth == null || !auth.startsWith("Bearer ")) {
            writeError(response, 401, "未登录或登录已过期");
            return false;
        }
        Claims claims = jwtUtil.parse(auth.substring(7));
        if (claims == null) {
            writeError(response, 401, "登录状态已失效，请重新登录");
            return false;
        }

        Long userId = Long.valueOf(claims.getSubject());
        String role = claims.get("role", String.class);
        UserContext.set(userId, role);

        // 管理端权限校验：普通用户不能访问后台接口
        if (path.startsWith("/api/admin/") && !"ADMIN".equals(role)) {
            writeError(response, 403, "无后台访问权限");
            return false;
        }
        return true;
    }

    @Override
    public void afterCompletion(HttpServletRequest request, HttpServletResponse response, Object handler, Exception ex) {
        UserContext.clear();
    }

    private void writeError(HttpServletResponse response, int code, String msg) throws Exception {
        response.setStatus(200);
        response.setContentType("application/json;charset=UTF-8");
        response.getWriter().write("{\"code\":" + code + ",\"msg\":\"" + msg + "\",\"data\":null}");
    }
}
