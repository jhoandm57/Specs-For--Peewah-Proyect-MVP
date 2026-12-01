---
id: F-08
titulo: Enviar recordatorios por correo
version: 0.2.0
fecha: 2026-12-01
estado: borrador
autores: [Juan Felipe Castro Reyes]
requisitos: [RF-14]
depende_de: [F-05, F-06, F-07]
---

# F-08 · Enviar recordatorios por correo

## Objetivo

El día programado de un recordatorio, el administrador lo envía por correo a los inscritos del evento con un botón. El sistema no envía nada por su cuenta: el envío lo pide el administrador. Es *Podría*: se implementa solo si hay tiempo.

## Flujo principal

1. El administrador abre un evento configurado (F-07) el día programado de uno de sus recordatorios.
2. El sistema le muestra ese recordatorio como "Pendiente de enviar", con el botón "Enviar recordatorio".
3. El administrador pulsa el botón.
4. El sistema envía un correo a cada inscrito con el nombre, la fecha y la modalidad del evento.
5. El sistema marca el recordatorio como enviado, con la fecha y el número de correos enviados, y el botón desaparece.

## Flujos alternos

- **A1 · Sin inscritos:** si el evento no tiene inscritos cuando el administrador pulsa el botón, el sistema no envía nada y marca el recordatorio como "Sin destinatarios".
- **A2 · Correo que falla:** si un correo no se puede entregar, el sistema lo reintenta una vez; si vuelve a fallar, lo anota como fallido.
- **A3 · Antes del día:** si todavía no llega el día programado, el recordatorio muestra su fecha y no tiene botón.
- **A4 · Día pasado sin enviar:** si el día programado pasó y el recordatorio no se envió, se muestra como "No enviado" y el botón sigue disponible.

## Reglas

- Solo se envían recordatorios de eventos configurados (F-06).
- Un recordatorio rechazado en F-05 no tiene botón y no se envía.
- Solo el administrador ve el botón; el colaborador ve el estado del recordatorio.
- Un evento puede tener varios recordatorios, los que quedaron en F-05 (por ejemplo, 14, 7 y 1 día antes del evento); cada uno tiene su propio día y su propio botón.
- Cada recordatorio se envía una sola vez, y cada inscrito recibe un solo correo por recordatorio.

## Estados

- **Cargando:** mientras se envía, el botón dice "Enviando…" y no se puede pulsar otra vez.
- **Vacío:** el recordatorio dice "Sin destinatarios" (A1).
- **Error:** si no se pudo enviar ningún correo, el sistema muestra "No se pudo enviar el recordatorio. Intenta de nuevo." y el recordatorio sigue pendiente. Si fallaron solo algunos, el administrador ve en la consulta del evento (F-07) cuántos.

## Datos

- Recordatorio: fecha programada, estado (pendiente, enviado o sin destinatarios), correos enviados y fallidos, y fecha de envío.
- Inscrito: nombre y correo electrónico.

## Criterios de aceptación

- **CA-1** Dado un evento configurado con 50 inscritos y un recordatorio para hoy, cuando el administrador pulsa "Enviar recordatorio", entonces los 50 reciben un correo y el recordatorio dice "Enviado · 50".
- **CA-2** Dado un recordatorio rechazado en F-05, cuando llega su día, entonces no aparece el botón y no se envía ningún correo.
- **CA-3** Dado un recordatorio para hoy y ningún inscrito, cuando el administrador pulsa el botón, entonces el recordatorio dice "Sin destinatarios".
- **CA-4** Dado un correo que falla dos veces, cuando el administrador consulta el evento, entonces ve "1 correo fallido" en ese recordatorio.
- **CA-5** Dado un recordatorio programado para dentro de 3 días, cuando el administrador abre el evento, entonces ve la fecha programada y no ve el botón.
- **CA-6** Dado un recordatorio ya enviado, cuando el administrador vuelve a abrir el evento, entonces ve "Enviado · 50" y no ve el botón.
- **CA-7** Dado un colaborador que abre el evento el día de un recordatorio, cuando ve el recordatorio, entonces ve su estado y no ve el botón.

## Fuera de alcance

- Que el sistema envíe los recordatorios por su cuenta, sin que el administrador lo pida.
- Que el administrador redacte el texto del correo.
- Otros canales, como mensajes de texto.

## Preguntas abiertas

- ¿El texto del correo es fijo o cambia según el tipo de evento?

## Historial

- 0.2.0 · 2026-12-01 · El envío pasa a ser bajo demanda, según la retroalimentación de la entrega 2: el administrador lo pide con un botón el día programado. Nuevos A3, A4, CA-5, CA-6 y CA-7, depende también de F-07 y cita RF-14 de requisitos 0.3.0.
- 0.1.0 · 2026-11-06 · Primera versión.
