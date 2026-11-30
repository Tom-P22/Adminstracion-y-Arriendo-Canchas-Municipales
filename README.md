# 🏟️ Sistema de Administración y Arriendo de Canchas Municipales

![Java](https://img.shields.io/badge/Java-21-orange?style=for-the-badge&logo=java)
![Spring Boot](https://img.shields.io/badge/Spring_Boot-4.0.6-brightgreen?style=for-the-badge&logo=spring)
![MySQL](https://img.shields.io/badge/MySQL-8.4-blue?style=for-the-badge&logo=mysql)
![Docker](https://img.shields.io/badge/Docker_Compose-Ready-2496ED?style=for-the-badge&logo=docker)

Bienvenido al repositorio central (master) del sistema de **Administracion y Arriendo de Canchas Municipales**. Este proyecto está construido utilizando una arquitectura de microservicios moderna, escalable y efímera, diseñada para separar las responsabilidades del negocio.

---

## 👥 Integrantes del Proyecto

Mesa técnica encargada del diseño arquitectónico, desarrollo back-end e integración del sistema de gestión municipal:

* **[Tomas Peña]** - *Desarrollador*
* **[Marcelo Salas]** - *Desarrollador*

## 📌 Tabla de Contenidos

1. [Descripción del Proyecto](#-descripción-del-proyecto)
2. [Tecnologías Principales](#tecnologias)
3. [Sobre la Arquitectura](#-sobre-la-arquitectura)
4. [Microservicios](#-microservicios)
5. [Levantar frontend y backend para la presentación](#levantar-frontend-y-backend-para-la-presentación)
6. [Archivos de despliegue](#archivos-de-despliegue)
---
## 📖 Descripción del Proyecto
Este sistema permite a los ciudadanos reservar canchas deportivas, realizar pagos en línea y consultar disponibilidad, mientras que la municipalidad puede gestionar mantenimientos, inventario y torneos mediante métricas en tiempo real.

---
Para desplegar el backend en AWS, consulta la [guía de EC2](ec2/README.md).

## Levantar frontend y backend para la presentación

### Requisitos

- Git y Bash. En Windows, usa **Git Bash** y abre Docker Desktop antes de ejecutar el script.
- Docker con el motor de contenedores Linux en ejecución y **Docker Compose v2.24.4 o posterior**.
- `curl`, OpenSSL y acceso a GitHub, Docker Hub, Maven Central y npm para la primera ejecución. Si algún repositorio requiere acceso, configura Git con tu cuenta.

React, Java y MySQL corren dentro de los contenedores. El script genera las claves locales y conserva el volumen MySQL entre ejecuciones.

### Descargar y arrancar

```bash
git clone https://github.com/Tom-P22/Adminstracion-y-Arriendo-Canchas-Municipales.git
cd Adminstracion-y-Arriendo-Canchas-Municipales
bash levantar-aacm.sh
```

La primera ejecución descarga las revisiones fijadas y compila las imágenes. Espera a que aparezca la URL `AACM:`. Si solo quieres descargar el código, ejecuta `bash levantar-aacm.sh --solo-descargar`. Las fuentes quedan en `aacm-presentacion/sources/`.

### Abrir y verificar

| Qué abrir | Dirección |
|---|---|
| Catálogo de AACM | [http://127.0.0.1:18090/productos](http://127.0.0.1:18090/productos) |
| Registro de vecino | [http://127.0.0.1:18090/registro](http://127.0.0.1:18090/registro) |
| Swagger UI | [http://127.0.0.1:18090/swagger-ui.html](http://127.0.0.1:18090/swagger-ui.html) |
| phpMyAdmin | [http://127.0.0.1:9013](http://127.0.0.1:9013) |

Para verificar la conexión con el backend, abre el catálogo o ejecuta `curl -f http://127.0.0.1:18090/api/v1/canchas/catalogo`. Registra una cuenta de vecino para iniciar sesión. Si el puerto está ocupado, ejecuta `AACM_PORT=18091 bash levantar-aacm.sh` y usa `18091` en las direcciones.

Swagger muestra los contratos. Varias especificaciones anuncian un servidor interno o el puerto `8080`. Para llamar a la API desde el equipo anfitrión, usa `http://127.0.0.1:18090` como base en Postman o `curl`.

### Administrar usuarios en MySQL

Abre phpMyAdmin con el usuario `aacm_app`. La contraseña es el valor de `MYSQL_APP_PASSWORD` en `aacm-presentacion/deploy/aacm.env`, generado para cada instalación.

En `bd_usuarios` → `usuarios`, busca la cuenta por correo y edita `Rol_usuario` para asignar `ADMIN` o `activo` para habilitarla o deshabilitarla. Después de cambiar un rol, vuelve a iniciar sesión para obtener un JWT con los permisos nuevos.

Si habías creado manualmente el contenedor `aacm-phpmyadmin` en el puerto 9013, detenlo con `docker stop aacm-phpmyadmin` antes de ejecutar el nuevo script. En EC2, puedes acceder a phpMyAdmin mediante un túnel SSH adicional al puerto 9013.

### Precios por cancha e implemento

En **Administración → Productos y canchas**, edita la cancha y cambia **Precio por bloque (CLP)**. Para los implementos, cambia **Precio en CLP** en su propio registro de Inventario. Los precios nuevos se aplican a reservas nuevas. Si alguien ya apartó un bloque, el pago conserva la tarifa registrada al reservar.

Las cuatro canchas de demostración reciben un precio inicial al arrancar si aún no tienen tarifa. Si una cancha creada anteriormente no tiene precio, un administrador debe asignárselo desde el panel.

### Webpay de prueba

Agrega `WEBPAY_TEST_COMMERCE_CODE` y `WEBPAY_TEST_API_KEY` a `aacm-presentacion/deploy/aacm.env` y vuelve a ejecutar el script. Si faltan las credenciales, el catálogo muestra la tarifa y el carrito avisa que el pago de prueba está deshabilitado antes de apartar un bloque. El retorno usa el origen del frontend. Si accedes por un origen distinto al configurado por el script, pasa `AACM_ORIGIN` con esa URL.

### Revisar o detener los contenedores

En Docker Desktop, abre **Containers** y busca el grupo `aacm-presentacion`. Puedes revisar los logs de cada servicio y detener el grupo. Al volver a ejecutar el script, se reutiliza el volumen de datos. Mantén el archivo `deploy/aacm.env` fuera de Git.

### Ejecutar en AWS EC2

En la instancia Linux, instala Git, Docker con Compose, `curl` y OpenSSL. Ejecuta el mismo script con un usuario que tenga acceso al motor de Docker. La aplicación escucha en la interfaz local de EC2. Desde tu PC, abre el túnel y usa las mismas direcciones de la tabla.

```bash
ssh -i ruta-a-tu-llave.pem -N -L 18090:127.0.0.1:18090 ec2-user@IP_DE_EC2
```

La [guía de EC2](ec2/README.md) cubre el despliegue del backend con imágenes preconstruidas.

<a name="tecnologias"></a>
## 🛠️ Tecnologías Principales

- **Lenguaje:** Java 21
- **Framework Principal:** Spring Boot 4.0.6
- **Ecosistema Cloud & Arquitectura:** Spring Cloud Gateway (API Gateway centralizado) y Service Discovery (Netflix Eureka)
- **Comunicación Inter-servicio:** WebClient / Feign Client (Manejo distribuido de solicitudes)
- **Documentación Técnica:** Swagger / OpenAPI UI (`springdoc-openapi`)
- **Pruebas Unitarias:** JUnit 5 + Mockito (Estructura organizativa Given-When-Then)
- **Persistencia:** Spring Data JPA / Hibernate
- **Base de Datos:** MySQL 8.4 en Docker, con `init.sql` para crear los esquemas
- **Seguridad:** Spring Security + Control de acceso mediante tokens JWT
- **Herramientas & DevOps:** Maven, Docker, Docker Compose, Git/GitHub, Lombok

---
## 📖 Sobre la Arquitectura

El ecosistema está diseñado bajo un enfoque de **Arquitectura de Microservicios Distribuida y Desacoplada**, garantizando escalabilidad, tolerancia a fallos y una estricta separación de responsabilidades funcionales. Los pilares arquitectónicos implementados son:

* **Patrón CSR Estricto:** Organización limpia del código fuente por paquetes aislados: `Controller` (orquestación exclusiva de peticiones y respuestas), `Service` (concentración absoluta de las reglas de negocio y validaciones del dominio) y `Repository/Model` (gestión dedicada de la capa de datos).
* **API Gateway Centralizado:** Uso de *Spring Cloud Gateway* como punto único de entrada del sistema (Puerto 8080), administrando de forma consistente el enrutamiento, prefijos de rutas, predicados y filtros de flujo de solicitudes hacia los servicios internos.
* **Service Discovery (Eureka):** Integración con un servidor de descubrimiento *Netflix Eureka*, permitiendo que los microservicios se registren de forma dinámica y localicen otros servicios sin necesidad de hardcodear direcciones IP o puertos en el entorno distribuido.
* **Interoperabilidad y Consumo REST:** Comunicación síncrona inter-servicio implementada eficientemente mediante `WebClient / Feign Client`, garantizando consistencia de datos, control de timeouts y mapeo riguroso de objetos a través de `DTO Requests` y `DTO Responses`.
 * **Persistencia:** El contenedor MySQL 8.4 crea los esquemas de los microservicios con `init.sql` y guarda los datos en un volumen de Docker.
* **Configuración Centralizada por Perfiles (YAML):** Organización de propiedades de entorno mediante archivos `.yml` o `.yaml`, aislando limpiamente parámetros sensibles, puertos y variables según el perfil de ejecución activo (`dev`, `test`, `prod`).
* **Manejo Global de Errores:** Implementación de un package centralizado de excepciones personalizadas utilizando `@ControllerAdvice`, garantizando el tratamiento adecuado de errores remotos y la devolución de códigos de respuesta HTTP semánticos y estandarizados.
* **Seguridad Perimetral y JWT:** Capa de seguridad stateless implementada con *Spring Security* y tokens *JSON Web Tokens (JWT)*, encargada de la validación de credenciales y la protección de endpoints críticos del negocio.
* **Calidad de Código y Cobertura:** Validación rigurosa de las reglas de negocio mediante una suite de pruebas unitarias (`JUnit 5` + `Mockito`) organizada bajo la estructura *Given-When-Then*, alcanzando y superando el **80% de cobertura de código (Code Coverage)** obligatorio.
---
## 📦 Microservicios

Las revisiones que descarga el instalador están en [`ec2/images.txt`](ec2/images.txt).

| Servicio | Responsabilidad |
|---|---|
| Eureka | Registro y descubrimiento de microservicios. |
| Gateway | Enrutamiento de las solicitudes de la API. |
| Usuarios | Cuentas, perfiles, noticias y solicitudes vecinales. |
| Auth | Validación de credenciales y emisión de JWT. |
| Canchas | Catálogo, recintos y tarifas por bloque. |
| Reservas | Disponibilidad, reservas y cancelaciones. |
| Soporte | Incidentes de cancha y respuestas municipales. |
| Reportes | Generación de informes municipales. |
| Inventario | Catálogo de artículos, existencias y precios unitarios. |
| Pagos | Órdenes y confirmaciones de Webpay de prueba. |
| Reseñas | Evaluaciones de reservas finalizadas. |
| Restricciones | Infracciones y validación de restricciones para reservar. |

Los microservicios se comunican dentro de la red de Docker. Para explorar sus API desde el equipo anfitrión, abre [Swagger UI de la demo](http://127.0.0.1:18090/swagger-ui.html) y selecciona el servicio.

## Archivos de despliegue

| Archivo | Para qué sirve |
|---|---|
| [`levantar-aacm.sh`](levantar-aacm.sh) | Descarga las revisiones y levanta el frontend y el backend. Usa `--solo-descargar` para obtener el código. |
| [`compose.ec2.yaml`](compose.ec2.yaml) | Define los servicios de Docker utilizados por el instalador y el despliegue de EC2. |
| [`init.sql`](init.sql) | Crea los esquemas de MySQL cuando se inicia un volumen nuevo. |
| [`ec2/`](ec2/) | Contiene las revisiones del backend, la configuración de ejemplo y los scripts de despliegue. |
| [`.github/workflows/`](.github/workflows/) | Construye y prueba las imágenes y permite desplegarlas en EC2. |
