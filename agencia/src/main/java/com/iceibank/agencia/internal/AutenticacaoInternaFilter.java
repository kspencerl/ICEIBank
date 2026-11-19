package com.iceibank.agencia.internal;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;
import java.io.IOException;

@Component
public class AutenticacaoInternaFilter extends OncePerRequestFilter {
    @Value("${interno.segredo}") private String segredo;
    @Override protected boolean shouldNotFilter(HttpServletRequest r) {
        String p = r.getRequestURI();
        return !(p.startsWith("/2pc/") || p.equals("/bully/eleicao") || p.equals("/bully/coordenador"));
    }
    @Override protected void doFilterInternal(HttpServletRequest req, HttpServletResponse res, FilterChain chain) throws IOException, ServletException {
        if (!segredo.equals(req.getHeader("x-token-interno"))) {
            res.setStatus(HttpServletResponse.SC_UNAUTHORIZED); res.setContentType("application/json");
            res.getWriter().write("{\"erro\":\"Token interno ausente ou invalido.\"}"); return;
        }
        chain.doFilter(req, res);
    }
}
