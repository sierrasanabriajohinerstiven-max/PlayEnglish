# Despliegue

La página y los servicios viven en el servidor `motostith.newonline.digital` (Ubuntu, Docker con Traefik de Coolify).
El juego online usa UDP 24680 directamente; la página (descargas y versión web en `/jugar/`) sale por HTTPS.

## Automático (GitHub Actions)

`.github/workflows/desplegar.yml` se ejecuta cuando el workflow **Pruebas** termina bien en `main`:

1. Instala Godot 4.7.2, sus plantillas y el SDK de Android.
2. `tools/publicar_ci.sh` exporta Windows, Android (firmado), servidor Linux y web, y genera `info.json`.
3. Sube todo por SSH y ejecuta `server/deploy/instalar.sh` (servicio `systemd` + contenedor `motostith-web`).
4. Comprueba que la página, el juego web y las descargas responden 200.

También se puede lanzar a mano: pestaña **Actions → Desplegar → Run workflow**.
El `versionCode` de Android sube solo (número de ejecución + 100).

### Configuración inicial (una vez)

```powershell
gh auth login
powershell -NoProfile -ExecutionPolicy Bypass -File tools/configurar_despliegue.ps1
```

Crea una clave SSH propia para Actions (`~/.ssh/motostith_deploy`), la autoriza en el servidor con `restrict`
y guarda estos secrets en el repositorio: `DEPLOY_SSH_KEY`, `DEPLOY_HOST`, `DEPLOY_KNOWN_HOSTS`,
`ANDROID_KEYSTORE_B64` y `ANDROID_KEYSTORE_PASSWORD`. El alias del keystore es `motostith`.

## Manual

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools/publicar.ps1 -Subir
```

## Notas

- Sin el keystore no se puede actualizar la app en los teléfonos: guarda copia de `C:\Users\Stiven\keystores\`.
- El servidor de juego no se publica por Coolify: no aparece en su panel.
- Si cambia el servidor o el dominio, actualiza `NetProtocol.PUBLIC_SERVER_HOST` y el secret `DEPLOY_HOST`.
