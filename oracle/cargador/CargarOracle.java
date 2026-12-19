import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

/**
 * Crea los esquemas BOVEDA_* y carga los scripts db/ de cada microservicio usando JDBC y el Wallet,
 * para equipos sin SQLcl ni sqlplus. Es idempotente: no recrea usuarios existentes ni recarga
 * esquemas que ya tienen tablas.
 *
 * Uso (desde boveda-infra, con las variables del .env cargadas):
 *   java -cp "ojdbc11.jar;oraclepki.jar" oracle/cargador/CargarOracle.java
 */
public class CargarOracle {

    private static final String[][] ESQUEMAS = {
        {"BOVEDA_USUARIOS", "DB_CLAVE_USUARIOS", "boveda-ms-usuarios"},
        {"BOVEDA_CATALOGO", "DB_CLAVE_CATALOGO", "boveda-ms-catalogo"},
        {"BOVEDA_PEDIDOS", "DB_CLAVE_PEDIDOS", "boveda-ms-pedidos"},
        {"BOVEDA_FORO", "DB_CLAVE_FORO", "boveda-ms-foro"},
        {"BOVEDA_MODERACION", "DB_CLAVE_MODERACION", "boveda-ms-moderacion"},
    };

    public static void main(String[] args) throws Exception {
        Map<String, String> env = System.getenv();
        String wallet = requerida(env, "WALLET_DIR").replace('\\', '/');
        String url = "jdbc:oracle:thin:@" + requerida(env, "DB_ALIAS") + "?TNS_ADMIN=" + wallet;
        Path repos = Path.of(env.getOrDefault("REPOS_DIR", ".."));

        try (Connection admin = DriverManager.getConnection(url, "ADMIN", requerida(env, "ORACLE_ADMIN_PASSWORD").strip())) {
            for (String[] esquema : ESQUEMAS) {
                crearUsuario(admin, esquema[0], requerida(env, esquema[1]));
            }
        }
        for (String[] esquema : ESQUEMAS) {
            try (Connection conexion = DriverManager.getConnection(url, esquema[0], env.get(esquema[1]).strip())) {
                cargar(conexion, esquema[0], repos.resolve(esquema[2]).resolve("db"));
            }
        }
        System.out.println("Listo.");
    }

    private static void crearUsuario(Connection admin, String usuario, String clave) throws SQLException {
        clave = clave.strip();
        if (clave.contains("\"")) {
            throw new IllegalArgumentException("La clave de " + usuario + " no puede tener comillas dobles");
        }
        try (PreparedStatement consulta = admin.prepareStatement("SELECT COUNT(*) FROM dba_users WHERE username = ?")) {
            consulta.setString(1, usuario);
            try (ResultSet fila = consulta.executeQuery()) {
                fila.next();
                if (fila.getInt(1) > 0) {
                    try (Statement sentencia = admin.createStatement()) {
                        sentencia.execute("ALTER USER " + usuario + " IDENTIFIED BY \"" + clave + "\"");
                    }
                    System.out.println(usuario + ": ya existe, se actualiza la clave");
                    return;
                }
            }
        }
        try (Statement sentencia = admin.createStatement()) {
            sentencia.execute("CREATE USER " + usuario + " IDENTIFIED BY \"" + clave + "\" QUOTA 100M ON DATA");
            sentencia.execute("GRANT CREATE SESSION, CREATE TABLE, CREATE SEQUENCE, CREATE VIEW TO " + usuario);
        }
        System.out.println(usuario + ": creado");
    }

    private static void cargar(Connection conexion, String usuario, Path carpeta) throws Exception {
        try (Statement sentencia = conexion.createStatement();
             ResultSet fila = sentencia.executeQuery("SELECT COUNT(*) FROM user_tables")) {
            fila.next();
            if (fila.getInt(1) > 0) {
                System.out.println(usuario + ": ya tiene " + fila.getInt(1) + " tablas, no se recarga");
                return;
            }
        }
        for (String archivo : new String[] {"01_esquema.sql", "02_datos.sql"}) {
            Path script = carpeta.resolve(archivo);
            if (!Files.exists(script)) {
                continue;
            }
            List<String> sentencias = separar(Files.readString(script, StandardCharsets.UTF_8));
            try (Statement sentencia = conexion.createStatement()) {
                for (String sql : sentencias) {
                    sentencia.execute(sql);
                }
            }
            System.out.println(usuario + ": " + archivo + " (" + sentencias.size() + " sentencias)");
        }
    }

    /** Separa por ';' fuera de comillas simples e ignora los comentarios de línea. */
    static List<String> separar(String texto) {
        List<String> sentencias = new ArrayList<>();
        StringBuilder actual = new StringBuilder();
        boolean enTexto = false;
        for (int i = 0; i < texto.length(); i++) {
            char c = texto.charAt(i);
            if (!enTexto && c == '-' && i + 1 < texto.length() && texto.charAt(i + 1) == '-') {
                while (i < texto.length() && texto.charAt(i) != '\n') {
                    i++;
                }
                actual.append('\n');
                continue;
            }
            if (c == '\'') {
                enTexto = !enTexto;
            }
            if (c == ';' && !enTexto) {
                agregar(sentencias, actual);
                actual.setLength(0);
            } else {
                actual.append(c);
            }
        }
        agregar(sentencias, actual);
        return sentencias;
    }

    private static void agregar(List<String> sentencias, StringBuilder sql) {
        String limpio = sql.toString().strip();
        if (!limpio.isEmpty() && !limpio.equalsIgnoreCase("COMMIT")) {
            sentencias.add(limpio);
        }
    }

    private static String requerida(Map<String, String> env, String nombre) {
        String valor = env.get(nombre);
        if (valor == null || valor.isBlank()) {
            throw new IllegalStateException("Falta la variable " + nombre + " en el .env");
        }
        return valor;
    }
}
