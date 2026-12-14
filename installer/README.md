# CW Smart Installer 1.0

Instalador de prueba para Windows 10/11 x64. Conserva el motor PowerShell original y el modo portable.
- Compilar desde Windows con Inno Setup 6.3+ y .NET Framework: ejecutar build.ps1 desde la carpeta installer.
- GitHub Actions: Build CW Smart Installer genera el EXE y SHA256, y comprueba instalación/desinstalación sin iniciar la app.
- Acceso directo, menú Inicio, UAC estándar, directorio fijo Program Files y desinstalador.
- La app sigue utilizando sus ubicaciones existentes de ProgramData y LocalAppData. Desinstalar no borra sesión, preferencias ni historial ni revierte ajustes de Windows.
- El actualizador de la app descarga y valida el motor como antes; en instalación local lo sustituye de forma atómica después de que la nueva ventana confirme el inicio.
- No se activa inicio automático con Windows. Se requiere probar login, sensores, actualizaciones y reinicio en un equipo Windows real antes de distribuir el Setup como estable.
- El instalador no está firmado digitalmente. No se deben ignorar advertencias de seguridad; verificar el origen y SHA256.

## CW Native Launcher 2.0
- El motor instalado y los accesos directos comparten AppUserModelID `CWTech.CWWinOptimizer`; el icono de inicio de sesion tambien es CW.
- Para renovar accesos directos de una instalacion anterior, cerrar CW-WinOptimizer y ejecutar el Setup nuevo. Desanclar el icono viejo de PowerShell si estaba anclado y anclar el acceso directo CW desde Inicio.
- PowerShell sigue siendo el motor interno. La identidad de barra de tareas debe verificarse en una sesion de escritorio interactiva.

## Icono transparente
El build genera un ICO multirresolucion con transparencia real a partir del logo dorado original, valida que las esquinas sean transparentes y lo utiliza para Setup y lanzador. El motor y sus recursos internos no se modifican.

## IconFix
El Setup y el lanzador usan iconos DIB de 32 bits con mascara AND para resoluciones pequenas y PNG para 256px. Se comprueba el icono extraido de cada EXE en tamanos pequeno y grande sobre fondo blanco. El nuevo archivo se llama CW-WinOptimizer-Setup-IconFix.exe para distinguirlo de la descarga previa y evitar reutilizar su nombre en la cache de Explorer. SHA256 se mantiene como archivo de texto de integridad.

## Identidad visual de la ventana
El Setup instala el ICO transparente en Program Files. El motor instalado usa ese recurso para login y ventana principal en lugar del ICO antiguo de ProgramData, con seleccion de fotograma WPF de 32px y soporte multirresolucion. El titulo se simplifica a CW-WinOptimizer | FREE o PRO. Se debe instalar el nuevo Setup para recibir el recurso ICO; el portable conserva su recurso previo.

## Icon clarity
El icono se limpia desde el original de mayor resolucion y se escala proporcionalmente con interpolacion bicubica para cada tamano. Se conservan tonos dorados oscuros y se evita blanquear los trazos. Se generan vistas de control sobre fondos claros y oscuros en build/icon-preview.

## Taskbar icon fix
El Setup instala CW-WinOptimizer-Taskbar.ico, un recurso con nombre nuevo para evitar la cache antigua. Los accesos directos y la ventana usan este mismo ICO; el motor asigna los iconos nativos grande y pequeno (WM_SETICON) al inicializar el HWND y libera los handles al cerrar. Corrige tambien la compilacion C# de Icon Clarity. Es necesario ejecutar el nuevo Setup y volver a anclar el acceso directo si Windows conserva el anterior.

## Native Engine 3.0 (experimental branch)
C# hosts Windows PowerShell 5.1 in an STA runspace inside CW-WinOptimizer.exe. The PowerShell source remains external and editable in GitHub. Installed update restart uses the same host with restricted staged filenames and Git blob validation; portable mode keeps the previous launch path. The preview branch does not publish the production update manifest or an installer. Before merging: test actual login, FREE/PRO, WPF panels, sensors, elevated operations, tray, benchmark, update download/restart/rollback, and compare CPU/RAM. Changes to the host itself require a new Setup. Do not install the preview over stable.

## Native Engine 3.0 Beta Setup (experimental)
The Beta uses a distinct Inno Setup AppId, Program Files directory CW-WinOptimizer-Native-Beta, shortcut group, taskbar identity, mutex, ProgramData and LocalAppData directories. It does not read the stable update channel. Updates require a new verified Beta Setup until a dedicated channel is implemented. CI publishes a ZIP artifact with the EXE and SHA256 only after native host and silent installer tests succeed. Interactive login, tray, sensors and optimizer functions are not yet validated. Windows settings themselves are system-wide, not isolated; do not apply optimizations from both editions concurrently. The installer is unsigned; verify origin and SHA256.
