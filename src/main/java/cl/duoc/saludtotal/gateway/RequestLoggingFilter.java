package cl.duoc.saludtotal.gateway;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.cloud.gateway.filter.GatewayFilterChain;
import org.springframework.cloud.gateway.filter.GlobalFilter;
import org.springframework.core.Ordered;
import org.springframework.http.server.reactive.ServerHttpRequest;
import org.springframework.stereotype.Component;
import org.springframework.web.server.ServerWebExchange;
import reactor.core.publisher.Mono;

import java.util.UUID;

/**
 * Filtro global: asigna un identificador a cada petición (cabecera X-Request-Id, que llega al backend)
 * y registra método, ruta, estado y duración. Nunca registra el token JWT ni el cuerpo.
 */
@Component
public class RequestLoggingFilter implements GlobalFilter, Ordered {

    static final String REQUEST_ID = "X-Request-Id";
    private static final Logger log = LoggerFactory.getLogger(RequestLoggingFilter.class);

    @Override
    public Mono<Void> filter(ServerWebExchange exchange, GatewayFilterChain chain) {
        String id = exchange.getRequest().getHeaders().getFirst(REQUEST_ID);
        if (id == null || id.isBlank()) {
            id = UUID.randomUUID().toString();
        }
        final String requestId = id;
        ServerHttpRequest request = exchange.getRequest().mutate().header(REQUEST_ID, requestId).build();
        exchange.getResponse().getHeaders().set(REQUEST_ID, requestId);
        long inicio = System.currentTimeMillis();

        return chain.filter(exchange.mutate().request(request).build()).doFinally(senal -> log.info(
                "[{}] {} {} -> {} ({} ms)",
                requestId,
                request.getMethod(),
                request.getURI().getPath(),
                exchange.getResponse().getStatusCode() != null ? exchange.getResponse().getStatusCode().value() : "-",
                System.currentTimeMillis() - inicio));
    }

    @Override
    public int getOrder() {
        return Ordered.HIGHEST_PRECEDENCE;
    }
}
