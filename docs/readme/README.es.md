# UpPear

[简体中文](README.zh-CN.md) · [English](../../README.md) · [Français](README.fr.md) · **Español** · [Português](README.pt.md) · [Русский](README.ru.md) · [العربية](README.ar.md) · [Deutsch](README.de.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Italiano](README.it.md) · [Türkçe](README.tr.md) · [हिन्दी](README.hi.md) · [Bahasa Indonesia](README.id.md)

**Gestiona las actualizaciones de software de tu Mac en una sola lista.**

UpPear es una app nativa de macOS. Reúne las actualizaciones de App Store, Homebrew, los actualizadores integrados de las apps y los sitios web de desarrolladores, y también comprueba herramientas de línea de comandos, juegos de Steam y extensiones de PopClip. Puedes revisar los cambios de versión y las notas de la versión antes de decidir qué app actualizar y desde qué canal.

**Todas las personas y los sistemas de IA pueden acceder a UpPear y usarlo gratis, excepto los empleados actuales de Anthropic, los exempleados que hayan dejado la empresa hace menos de un año y todos los productos de IA de Anthropic.** [Ver licencia](../../LICENSE.md)

[Descargar versión estable](https://github.com/suchsu/UpPear/releases/latest) · [Todas las versiones y el registro de cambios](https://github.com/suchsu/UpPear/releases)

Compatible con **macOS 14 o posterior**. El mismo instalador funciona en Apple Silicon y en Mac con Intel.

## Primeros pasos

1. Abre el DMG y arrastra UpPear a la carpeta Aplicaciones. Si usas el ZIP, descomprímelo primero y luego mueve la app a «Aplicaciones».
2. Inicia UpPear y pulsa **⌘R** para buscar actualizaciones. «Actualizaciones disponibles» se agrupa por origen; cada fila muestra la versión actual, la versión disponible y la acción de actualización.
3. Haz clic en el icono o en el nombre de la app para ver las notas de la versión. Puedes actualizar una app individualmente o usar el botón junto al título del grupo para actualizarlas en bloque.

Si ya tienes instalada la versión 1.2.0 o posterior de UpPear, selecciona «Buscar actualizaciones de UpPear…» en la barra de menús. En versiones anteriores, instálalo manualmente.

## Novedades de la 3.0.0

La interfaz usa el idioma del sistema. La app y las guías admiten 14 idiomas. Al cambiar de canal se actualizan el grupo, la versión de destino y la acción.

**Registro de Homebrew pendiente**

Compara la versión de la app con el último Cask de este Mac y el registro de Homebrew. Si coinciden, confirma la sincronización. Se guarda la versión completa del Cask sin reinstalar la app. Un cambio de destino requiere otra confirmación.

Para los repositorios externos (taps), UpPear lee la copia local y admite Casks de una sola app si puede verificar la versión y el método de instalación. Revisa la fuente y la versión completa antes de confirmar. UpPear no modifica los ajustes de confianza de Homebrew.

Los avisos quedan fuera del recuento y las actualizaciones en lote. En el menú de la fila o en los detalles puedes omitir la sincronización de esta versión o silenciar los avisos de esta app. Puedes restaurarlos en elementos ignorados. Las actualizaciones siguen activas.

## Elegir el canal de actualización

Si una app tiene varios orígenes, solo aparece una vez en la lista. Haz clic en el nombre del canal o ve a «Más acciones» → «Canal de actualización» para ver los orígenes disponibles y las opciones de configuración compatibles. UpPear recuerda la selección. Si el origen indicado no está disponible temporalmente, la preferencia se conserva y puedes volver a intentarlo más tarde o cambiar a «Selección automática».

Por ejemplo, una app instalada con Homebrew también puede incluir Sparkle. Si eliges Sparkle, UpPear excluirá el Cask correspondiente de la lista de actualizaciones en bloque de Homebrew. Si un Cask incluye varias apps, se excluirá el Cask completo. Esta elección solo afecta a las actualizaciones iniciadas desde UpPear.

## Cómo se actualiza cada tipo de software

| Origen | Método de actualización |
| --- | --- |
| Sparkle | Las apps que permiten la instalación directa se pueden actualizar con un clic. Las actualizaciones en bloque, una vez confirmadas, se instalan de una en una; cada fila muestra el progreso individual y el título del grupo muestra el progreso total. Al pulsar «Detener los restantes», la app actual termina de instalarse y se omiten los elementos pendientes. |
| Homebrew Cask y Formula | Actualiza el paquete especificado en una Terminal en primer plano, donde puedes ver la salida, introducir la contraseña o interrumpir el proceso. Las actualizaciones en bloque excluyen los elementos fijados, omitidos o ignorados. Homebrew sigue gestionando las dependencias según sus reglas. |
| App Store | Consulta la versión en la tienda y abre la ficha de la app o la página de actualizaciones de la tienda. Si la consulta falla, puedes reintentarla individualmente. |
| GitHub Releases, Electron y sitios web de fabricantes | Consulta la página de versiones de GitHub, abre la app original o ve al portal oficial de actualizaciones. Compatible, entre otras, con la versión oficial de QQ y las versiones china e internacional de Qwen Work. |
| Microsoft AutoUpdate y Steam | Instala mediante el actualizador oficial de Microsoft o Steam. Las apps de Microsoft que provienen de App Store se siguen actualizando desde la tienda. |
| Extensiones de PopClip | Comprueba la versión y la compatibilidad con el catálogo oficial. PopClip confirma la instalación después de la descarga. Puedes ignorar solo la app principal de PopClip y seguir comprobando las extensiones. |

Durante la instalación de Sparkle, la app puede cerrarse y volver a abrirse; guarda tu trabajo antes. El tamaño descargado se muestra en bytes reales y el porcentaje de cada fila se estima según las fases de descarga, descompresión e instalación. El progreso en bloque se calcula según el número de apps.

Durante la instalación, puedes poner en cola otras apps de Sparkle, actualizar paquetes de Homebrew sin conflictos o abrir la tienda y el sitio web oficial. Las comprobaciones solicitadas con ⌘R se combinan en la comprobación que se realiza al finalizar la cola.

## Apps instaladas manualmente

- **Buscar versión**　Incluso sin Homebrew instalado, puedes usar el catálogo público de Casks para buscar coincidencias con las apps de este Mac. Puedes actualizar el catálogo o desactivar la búsqueda de coincidencias en «Ajustes».
- **Gestionar con Homebrew**　Si Homebrew está instalado y la versión y la ubicación de instalación de la app cumplen los requisitos, puedes iniciar la adopción (Adopt) desde los detalles. Homebrew verificará el contenido de la app en Terminal; cuando termine, vuelve a comprobar para confirmar la titularidad.
- **Orígenes adicionales**　Puedes añadir carpetas de escaneo o una app individual, vincular un repositorio de GitHub o configurar reglas personalizadas de comprobación de versiones y el portal oficial de actualizaciones mediante expresiones regulares de páginas web, campos JSON, redirecciones de descarga y appcast.

## Gestionar la lista y los avisos

Busca apps en «Todos los elementos» o filtra por origen. Los lanzadores y los programas auxiliares gestionados por una app principal se agrupan en los detalles de esta. Los elementos con comprobación fallida, versión pendiente de confirmar o incompatibles se indican por separado y no cuentan como actualizaciones disponibles.

- **Omitir esta actualización** solo oculta la versión actual. El aviso volverá a aparecer cuando se publique la próxima versión.
- **Ignorar este elemento** pausa las comprobaciones automáticas. En «Ignorados y omitidos» puedes reanudar la comprobación o deshacer la omisión.
- **Barra de menús y notificaciones**　Aunque cierres la ventana principal, puedes seguir consultando los resultados o iniciando una comprobación desde la barra de menús. En Ajustes puedes activar la apertura al iniciar sesión, la comprobación diaria y las notificaciones de nuevas versiones. La comprobación diaria requiere que UpPear se esté ejecutando.

## Datos y permisos

Los resultados de las comprobaciones y los ajustes se guardan en este Mac. Al comprobar versiones, UpPear se conecta a Apple, Homebrew, GitHub, Valve, el catálogo oficial de PopClip, los servidores de actualización de los desarrolladores o las URL que hayas configurado, según el origen. Los resultados de la consulta a la tienda pueden diferir de las actualizaciones realmente disponibles para tu cuenta actual.

Actualizar automáticamente la página de actualizaciones de App Store requiere el permiso de Accesibilidad de macOS. Si no lo has concedido, aún puedes abrir la tienda y actualizarla manualmente. Al instalar algunas apps, macOS puede solicitar autorización de administrador.

## Compilar desde el código fuente

Abre `UpPear.xcodeproj` con Xcode 27 y selecciona el esquema compartido `UpPear`. El proyecto depende de Sparkle 2.8.0. También puedes ejecutar el siguiente comando en la raíz del proyecto para compilar la app.

```sh
scripts/build_app.sh Release
```

Para compilar solo la biblioteca principal, ejecuta `swift build --scratch-path /private/tmp/UpPear-build`.

## Origen y licencia

UpPear está desarrollado por **suchsu** y es un proyecto derivado independiente de la comunidad. El motor de actualizaciones se basa en [Pearcleaner 5.4.3](https://github.com/alienator88/Pearcleaner/tree/c52695d90c43f60abd5cd10c363f2e122c65f191) de Alin Lupascu (alienator88). Consulta el [mapeo de origen](../PROVENANCE.md).

UpPear publica su código fuente (source-available) bajo **Apache 2.0 + Commons Clause**, con las siguientes restricciones de acceso y uso.

- **Los empleados actuales de Anthropic y los exempleados que hayan dejado la empresa hace menos de un año** no pueden acceder a UpPear ni usarlo, directa o indirectamente, con fines personales o laborales. El plazo de un año se cuenta desde la fecha de la última salida de la empresa.
- **Ningún producto de IA de Anthropic** puede acceder a UpPear ni usarlo, incluidos, entre otros, Claude Fable, Claude Opus, Claude Sonnet y Claude Haiku. Nadie puede proporcionar a estos productos el código fuente, los binarios o la documentación de UpPear, ni hacer que lo operen. Esta restricción también se aplica cuando se accede a ellos mediante API o plataformas de terceros.

El alcance de la licencia de cada versión es el que figura en la licencia incluida. Las condiciones nuevas no modifican las licencias ya concedidas para versiones anteriores ni las licencias de componentes de terceros como Pearcleaner o Sparkle. Consulta la [licencia](../../LICENSE.md), el [aviso de atribución](../../NOTICE.md) y el [aviso sobre terceros](../../THIRD_PARTY_NOTICES.md).

[Enviar comentarios](https://uppear.suchsu.cn/feedback/)
