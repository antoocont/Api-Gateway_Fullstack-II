package cl.duoc.saludtotal.gateway;

import com.sun.net.httpserver.HttpServer;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;

import java.io.IOException;
import java.net.InetSocketAddress;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;

/**
 * Levanta el gateway real y un "backend" falso (servidor HTTP del JDK) para comprobar el ruteo,
 * el paso del token y el identificador de petición, sin necesitar MySQL ni el backend verdadero.
 */
@SpringBootTest(
        webEnvironment = SpringBootTest.WebEnvironment.DEFINED_PORT,
        properties = {"server.port=18080", "CORS_ALLOWED_ORIGINS=http://front.test"})
class GatewayRoutingTest {

    private static HttpServer backend;
    private static final HttpClient http = HttpClient.newHttpClient();

    private static synchronized void levantarBackendFalso() throws IOException {
        backend = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        backend.createContext("/api/v1/especialidades", ex -> responder(ex, 200, "[\"Cardiologia\"]"));
        backend.createContext("/api/v1/eco", ex -> {
            String auth = ex.getRequestHeaders().getFirst("Authorization");
            String rid = ex.getRequestHeaders().getFirst("X-Request-Id");
            responder(ex, 200, "{\"auth\":\"" + auth + "\",\"rid\":\"" + (rid != null) + "\"}");
        });
        backend.start();
    }

    @AfterAll
    static void detenerBackendFalso() {
        backend.stop(0);
    }

    @DynamicPropertySource
    static void rutas(DynamicPropertyRegistry registry) {
        // Se evalúa al crear el contexto de Spring: el backend falso debe existir antes para conocer su puerto.
        registry.add("BACKEND_URL", () -> {
            try {
                if (backend == null) {
                    levantarBackendFalso();
                }
            } catch (IOException e) {
                throw new IllegalStateException(e);
            }
            return "http://127.0.0.1:" + backend.getAddress().getPort();
        });
    }

    private static void responder(com.sun.net.httpserver.HttpExchange ex, int estado, String cuerpo) throws IOException {
        byte[] bytes = cuerpo.getBytes(StandardCharsets.UTF_8);
        ex.getResponseHeaders().add("Content-Type", "application/json");
        ex.sendResponseHeaders(estado, bytes.length);
        ex.getResponseBody().write(bytes);
        ex.close();
    }

    private HttpResponse<String> get(String ruta, String... cabeceras) throws Exception {
        HttpRequest.Builder b = HttpRequest.newBuilder(URI.create("http://127.0.0.1:18080" + ruta)).GET();
        if (cabeceras.length > 0) {
            b.headers(cabeceras);
        }
        return http.send(b.build(), HttpResponse.BodyHandlers.ofString());
    }

    @Test
    void rutaApiV1LlegaAlBackend() throws Exception {
        HttpResponse<String> r = get("/api/v1/especialidades");
        assertEquals(200, r.statusCode());
        assertEquals("[\"Cardiologia\"]", r.body());
    }

    @Test
    void reenviaAuthorizationYAgregaRequestId() throws Exception {
        HttpResponse<String> r = get("/api/v1/eco", "Authorization", "Bearer abc.def.ghi");
        assertEquals(200, r.statusCode());
        assertEquals("{\"auth\":\"Bearer abc.def.ghi\",\"rid\":\"true\"}", r.body());
        assertNotNull(r.headers().firstValue("X-Request-Id").orElse(null));
    }

    @Test
    void rutaDesconocidaDa404() throws Exception {
        assertEquals(404, get("/otra-cosa").statusCode());
    }

    @Test
    void corsSoloPermiteElOrigenConfigurado() throws Exception {
        HttpResponse<String> ok = get("/api/v1/especialidades", "Origin", "http://front.test");
        assertEquals("http://front.test", ok.headers().firstValue("Access-Control-Allow-Origin").orElse(null));

        HttpResponse<String> ajeno = get("/api/v1/especialidades", "Origin", "http://malo.test");
        assertNull(ajeno.headers().firstValue("Access-Control-Allow-Origin").orElse(null));
    }
}
