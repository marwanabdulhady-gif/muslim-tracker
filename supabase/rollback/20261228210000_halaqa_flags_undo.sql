-- Undo 20261228210000_halaqa_flags: the halaqa without flags again.
begin;
drop function if exists public.halaqa_here(int, text);
alter table public.halaqa_seen drop column if exists country;
commit;
