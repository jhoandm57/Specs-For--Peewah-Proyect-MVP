# Reporte de specs · Recomendador de Eventos para Peewah

Fecha: 2026-12-02 · Revisado: prd 0.2.0 · requisitos 0.4.0 · spine 0.4.0 · modelo 0.1.3 · 9 specs

## Métricas

- **Completitud** (verde): 17/17 · 100 % (RF-01 a RF-17)
- **Trazabilidad** (verde): RF → objetivo 17/17 · 100 %; spec → RF 9/9 · 100 %
- **Verificabilidad** (verde): 68/68 · 100 % (ninguna spec sin criterios)
- **Ambigüedad** (verde): 0
- **Consistencia** (rojo): 3 (F-04 · Preguntas abiertas frente a TS-06; F-06 frente a la app; F-02 · Fuera de alcance frente a la app)
- **Atomicidad** (verde): 0
- **Pureza funcional** (rojo): 3 (F-01: "Supabase" en Estados, Datos y CA-7; F-08: "EmailJS" en Preguntas abiertas; F-09: "Supabase Storage" en el resumen, A2 y Datos)
- **Preguntas abiertas:** 6 (F-04: 3, F-05: 1, F-06: 1, F-08: 1). Bajan de 8 a 6 frente al reporte anterior.
- **Avance de implementación:** 9/9 · 100 % (9 implementadas, 0 aprobadas)
- **Estabilidad:** sin cambios mayores (todas en 0.x; F-04, F-05 y F-08 son las que más versiones llevan, 4 cada una)

## Correcciones aplicadas desde el reporte anterior

Tres rondas de crítica sobre F-03 y F-04 (2026-12-02), aplicadas en F-03 0.2.1, F-04 0.3.1, TS-03 0.2.0, TS-04 0.2.0, modelo 0.1.3 y el código:

1. **F-03 · A2 y Criterios de aceptación (`v0.2.1`).** La fecha "futura" se cambió por "no puede ser anterior a hoy" (el día de hoy se acepta, como hace la app). Se agregan CA-7 (cambiar el evento de referencia), CA-8 (solo administrador) y CA-9 (tamaño 0). El historial ya no nombra tecnología.
2. **F-04 · A1, Reglas, Estados, Datos y Criterios de aceptación (`v0.3.1`).** A1 pasa a "Sin eventos similares"; CA-1 aclara que un evento que rechazó un bloque no es su origen; se escriben las reglas de origen y del aviso típico; se agregan los estados "Guardando una decisión" y "Error al guardar una decisión"; el contenido final queda definido; se agregan CA-9 (vacío), CA-10 (regenerar al cambiar tipo o modalidad) y CA-11 (error al guardar). El aviso dice "de la categoría <tipo>" en vez de "de un <tipo>".
3. **`docs/modelo.md` · recomendacion_bloques (`v0.1.3`).** `contenido_final` dice lo mismo que la app y el seed: lo sugerido si se aceptó, lo escrito si se editó, lista vacía si se rechazó y nulo mientras está pendiente.
4. **TS-03, TS-04 e `impl_progress.md`.** Pasan a implementadas, apuntan a F-03 0.2.1 y F-04 0.3.1 y trazan los CA nuevos. T-17 y T-21 dicen qué CA se comprueban a mano (F-03 CA-3, F-04 CA-7) o dependen de otra spec (F-04 CA-6).
5. **Código de F-03 y F-04 (T-15 a T-21).** Se corrigieron errores que dejó el agente: el campo de asistentes no seguía al evento de referencia, las sugerencias viejas volvían si el paso 2 fallaba tras cambiar el tipo, un error al guardar una decisión deshacía las de otros bloques, los bloques podían salir desordenados y el mensaje "Revisa tu conexión" escondía el error real. Los servicios validan administrador y organización (AD-09) y comprueban que la fila exista. Cada arreglo tiene su prueba.

Se dejaron fuera a propósito, con su razón:

- Las reglas de estilo de `docs/standard_code.md` en código anterior (imports relativos, `VoidCallback`, `MaterialPageRoute`): tocan archivos de todo el equipo.
- Pruebas unitarias de los servicios contra Supabase: hoy se prueba con servicios falsos y a mano en la app.

## Correcciones propuestas

1. **F-04 · Preguntas abiertas.** La tercera pregunta ("¿Cómo llegan el día, la hora, el responsable y el plazo…?") ya está resuelta en TS-06 · Decisión, opción A: antes del resumen se copian del evento de origen de cada bloque y lo que falte se pide en el resumen. Propuesta: cerrarla en F-04 con una línea que remita a F-06, y subir F-04 a 0.3.2.
2. **F-06 · Flujo principal, Reglas, Estados y Criterios de aceptación.** F-06 sigue en 0.2.0 (2026-11-06) y no dice lo que la app ya hace: el resumen completa el día, la hora, el responsable y el plazo, pide lo que falta ("Escribe la hora de esta actividad", "Escribe cuántos días antes vence") y no deja confirmar hasta llenarlo. Propuesta: agregar esa regla y un criterio, por ejemplo: Dado un cronograma editado con una actividad nueva, cuando el administrador llega al resumen, entonces ve "Escribe la hora de esta actividad" y no puede confirmar hasta escribirla. Anotar la implementación en el Historial.
3. **F-02 · Fuera de alcance y F-06 · Preguntas abiertas.** F-02 dice que editar o borrar un evento anterior queda fuera, y F-06 pregunta si un evento configurado se puede volver a editar; pero la app ya edita y elimina eventos desde el detalle (T-13). Propuesta: decidir si queda; si queda, pasarlo a F-07 (Flujos alternos y un criterio por acción), quitarlo de Fuera de alcance de F-02 y cerrar la pregunta de F-06.

Además, para la pureza funcional: en F-01 cambiar "Supabase" por "el servidor" y "en Supabase quedan" por "quedan guardados"; en F-09 "Supabase Storage" por "el almacenamiento de archivos" (como dice RF-17); en F-08 dejar la pregunta sin nombrar EmailJS (eso va en TS-08).

## Lo que está bien

- **Completitud y trazabilidad al 100 %:** los 17 RF están bajo un objetivo del PRD y cubiertos por alguna spec, y las 9 specs citan al menos un RF. RF-16 (registro) y RF-17 (foto de perfil), que no estaban en el reporte anterior, ya tienen spec (F-01 y F-09).
- **Verificabilidad al 100 %:** los 68 criterios tienen la forma Dado / cuando / entonces con un resultado que se ve.
- **Sin ambigüedad ni atomicidad:** no quedan palabras vagas y cada spec describe una sola función.
- **Índice al día:** `docs/specs/README.md` tiene la versión y el estado reales de las 9 specs.
- **Historiales completos:** cada cambio de hoy quedó anotado en el Historial de su spec, con la razón.
