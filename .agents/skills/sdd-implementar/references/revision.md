# Revisión antes de marcar

- [ ] Solo son `StatefulWidget` las Screens, las Pages y los formularios. Todo lo demás es `StatelessWidget`.
- [ ] El estado nuevo vive en el State de la Screen (o de la Page, si solo ella lo usa) y cambia con `setState`.
- [ ] Los modelos no se mutan: se reemplazan con `copyWith`.
- [ ] Los componentes reciben los datos por el constructor y avisan con `Function()` o `Function(Tipo)`.
- [ ] Solo los servicios usan `Supabase.instance.client`. Las Screens llaman a los servicios.
- [ ] Imports del proyecto con `package:`, ninguno relativo.
- [ ] Código en inglés, textos de la interfaz en español.
- [ ] Después de un `await`, `if (!mounted) return;` antes de usar `context` o `setState`.
- [ ] `flutter analyze` sin errores.

## Reglas de Peewah

Salieron de corregir al agente en este proyecto. Cada una dice qué pasó.

- [ ] La Screen muestra un mensaje distinto por cada tipo de error del servicio (sin permiso, no encontrado, sin conexión, otro). Nunca un solo "Revisa tu conexión" para todo. *Por qué:* en F-03 el agente atrapaba cualquier error con ese mensaje; al probar a mano siempre salía, aunque había internet, y escondía las causas reales: faltaban las categorías del seed y una consulta llegaba mal.
- [ ] Una relación de una tabla consigo misma (por ejemplo `events.base_event_id`) no se pide dentro del `select`: llega como lista y no como un objeto. Se consulta aparte. *Por qué:* era la consulta que llegaba mal en F-03.
- [ ] Si la tarea depende de datos del seed (categorías, eventos típicos, historial), la prueba a mano lo dice: "antes, corre `supabase/seed.sql`". *Por qué:* sin las categorías, guardar el evento fallaba con no encontrado.
- [ ] Mientras RLS esté diferido, el servicio filtra por el `organization_id` del usuario y revisa `isAdmin` donde la spec lo pide (AD-09). Esconder el botón en la pantalla no basta.
- [ ] Un `update` o `delete` pide `.select()` y, si no tocó ninguna fila, lanza no encontrado.
- [ ] Cada servicio nuevo tiene su servicio falso en `test/helpers/`, con las mismas validaciones de rol que el real.