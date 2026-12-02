-- Datos de referencia de Peewah.
-- Se puede correr varias veces: no duplica filas.

-- Tipos de evento de F-03. El texto debe ser igual a EventCategory.label
-- en lib/models/event.dart, porque la app busca la categoría por nombre.
insert into categories (name) values
  ('Congreso'),
  ('Feria'),
  ('Seminario'),
  ('Taller')
on conflict (name) do nothing;
