# Backend AACM en AWS EC2

GitHub Actions construye las imágenes de los 12 servicios desde las revisiones de [images.txt](images.txt) y arranca el stack con MySQL en el runner. La prueba comprueba el catálogo público y que una ruta protegida exige autenticación. EC2 recibe las imágenes ya construidas y conserva MySQL en el volumen Docker del proyecto **aacm-ec2**.

La consola de Eureka, MySQL y los puertos de los microservicios quedan dentro de Docker. El Gateway escucha en `127.0.0.1:8080` dentro de EC2. React usa un túnel SSH para las pruebas. Para publicar la aplicación fuera del equipo de pruebas, configura primero un punto de entrada HTTPS para el Gateway.

## Preparar EC2

1. Usa una instancia Linux x86-64 con Docker Engine, Docker Compose v2, Bash, curl y OpenSSL. El usuario SSH debe poder ejecutar `docker info`. Deja espacio para las imágenes, los despliegues y el volumen de MySQL. El acceso SSH debe estar habilitado desde el equipo o runner que hará el despliegue.
2. Entra por SSH y genera la configuración del backend una sola vez. El bloque conserva la configuración existente por si se vuelve a ejecutar.

   ~~~bash
   umask 077
   mkdir -p "$HOME/aacm"
   if [ ! -e "$HOME/aacm/.env" ]; then
     (
       set -e
       set -o noclobber
       for key in MYSQL_ROOT_PASSWORD MYSQL_APP_PASSWORD JWT_SECRET AUTH_USUARIOS_SECRET PAGOS_RESERVAS_SECRET; do
         printf '%s=%s\n' "$key" "$(openssl rand -hex 32)"
       done > "$HOME/aacm/.env"
     )
   fi
   ~~~

   [backend.env.example](backend.env.example) lista las variables. Las contraseñas de MySQL se aplican al inicializar un volumen nuevo. Para rotarlas en una base ya usada, actualiza también los usuarios de MySQL.

## Construir y desplegar

Publica las revisiones pendientes de Gateway y Canchas en sus repositorios, y el workflow de infraestructura en la rama por defecto de GitHub. Si un repositorio de `images.txt` es privado, configura `AACM_SOURCE_TOKEN` con permiso de lectura a los repositorios que lo requieran.

### Opción recomendada para el laboratorio

1. Ejecuta **AACM backend en EC2** en GitHub Actions con `deploy` desmarcado. Cuando termine, descarga y extrae `aacm-ec2-<TAG>`. El archivo `BUILD_TAG` contiene el valor de `<TAG>`.
2. Usa tu conexión SSH habitual para crear `~/aacm/releases/<TAG>` en EC2 y copia allí el contenido extraído con SCP. Deben quedar `compose.ec2.yaml`, `init.sql`, `images.tar.gz` y el directorio `ec2/` con sus dos archivos.
3. En EC2, reemplaza `<TAG>` por el valor de `BUILD_TAG` y ejecuta:

   ~~~bash
   cd "$HOME/aacm/releases/<TAG>"
   docker image load -i images.tar.gz
   bash ec2/apply-release.sh "$(cat BUILD_TAG)"
   ~~~

### Transferencia automática desde GitHub Actions

Si el runner tiene conectividad SSH permitida a EC2, configura los secretos `EC2_HOST`, `EC2_USER` y `EC2_SSH_KEY` en GitHub. Agrega la variable `EC2_KNOWN_HOSTS` con una línea `<EC2_HOST> ssh-ed25519 <clave pública del host>`, verificada en la instancia. Ejecuta el workflow con `deploy` marcado. El runner valida el stack antes de transferirlo.

## Probar desde el frontend

Abre el túnel en una terminal de tu PC. Usa la misma llave y el mismo usuario con los que entras a EC2.

~~~powershell
ssh -i "ruta\a\tu-llave.pem" -o ExitOnForwardFailure=yes -N -L 127.0.0.1:18080:127.0.0.1:8080 ec2-user@HOST_EC2
~~~

En otra terminal, desde la carpeta del frontend, inicia Vite apuntando al túnel. Si el puerto 5173 ya está ocupado, Vite mostrará otro puerto en la terminal.

~~~powershell
$env:AACM_GATEWAY_URL = "http://127.0.0.1:18080"
npm run dev:api
~~~

Abre `/productos` en la URL de Vite y revisa las canchas sin sesión. Una base EC2 nueva comienza sin las cuentas de tu PC. Para probar el inicio de sesión, registra un usuario de prueba con rol `USER` mediante `POST /api/v1/usuarios` en `http://127.0.0.1:18080` y usa sus credenciales en React.
