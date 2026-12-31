-- La finca pasa del nivel 10. Aplicar antes de repartir una versión del juego con más niveles.
alter table public.players drop constraint players_level_check, add constraint players_level_check check (level between 0 and 99);
