-- Tabelas vão para o esquema public (a API do Supabase enxerga) e ficam restritas ao dono.
alter table controle_vendas.clientes set schema public;
alter table controle_vendas.fornecedores set schema public;
alter table controle_vendas.vendas set schema public;
alter table controle_vendas.compras set schema public;
alter table controle_vendas.despesas_fixas set schema public;
alter table controle_vendas.socios set schema public;
drop view controle_vendas.fechamento;
drop schema controle_vendas;

create view public.fechamento with (security_invoker = true) as
with m as (
  select mes from public.vendas union
  select mes from public.compras union
  select mes from public.despesas_fixas),
v as (select mes, sum(valor) bruto, sum(valor*nf_pct/100) nf, sum(valor*ticket_pct/100) ticket, count(*) qtd
      from public.vendas group by mes),
c as (select mes, sum(custo) custo, count(*) qtd from public.compras group by mes),
f as (select mes, sum(valor) fixas from public.despesas_fixas group by mes)
select m.mes,
  coalesce(v.bruto,0) vendas_brutas, round(coalesce(v.nf,0),2) nf, round(coalesce(v.ticket,0),2) ticket,
  coalesce(c.custo,0) custo, coalesce(f.fixas,0) despesas_fixas,
  round(coalesce(v.bruto,0)-coalesce(v.nf,0)-coalesce(v.ticket,0)-coalesce(c.custo,0)-coalesce(f.fixas,0),2) liquido,
  coalesce(v.qtd,0) qtd_vendas, coalesce(c.qtd,0) qtd_compras
from m left join v using(mes) left join c using(mes) left join f using(mes);

-- Dono: a primeira conta que entrar no sistema.
create table public.dono(
  id boolean primary key default true check (id),
  user_id uuid not null references auth.users(id) on delete cascade,
  criado_em timestamptz not null default now());
alter table public.dono enable row level security;

create schema if not exists privado;
revoke all on schema privado from public, anon;
grant usage on schema privado to authenticated;

create function privado.eh_dono() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists(select 1 from public.dono where user_id = (select auth.uid()))
$$;
revoke all on function privado.eh_dono() from public, anon;
grant execute on function privado.eh_dono() to authenticated;

create function public.reivindicar_dono() returns boolean
language plpgsql security definer set search_path = '' as $$
begin
  if (select auth.uid()) is null then return false; end if;
  insert into public.dono(user_id) values ((select auth.uid())) on conflict (id) do nothing;
  return exists(select 1 from public.dono where user_id = (select auth.uid()));
end $$;
revoke all on function public.reivindicar_dono() from public, anon;
grant execute on function public.reivindicar_dono() to authenticated;

create policy "dono le" on public.dono for select to authenticated using (user_id = (select auth.uid()));

revoke all on public.clientes, public.fornecedores, public.vendas, public.compras, public.despesas_fixas, public.socios, public.fechamento, public.dono from anon;
grant select, insert, update, delete on public.clientes, public.fornecedores, public.vendas, public.compras, public.despesas_fixas, public.socios to authenticated;
grant select on public.fechamento, public.dono to authenticated;
grant usage on all sequences in schema public to authenticated;

create policy "so dono" on public.clientes for all to authenticated using ((select privado.eh_dono())) with check ((select privado.eh_dono()));
create policy "so dono" on public.fornecedores for all to authenticated using ((select privado.eh_dono())) with check ((select privado.eh_dono()));
create policy "so dono" on public.vendas for all to authenticated using ((select privado.eh_dono())) with check ((select privado.eh_dono()));
create policy "so dono" on public.compras for all to authenticated using ((select privado.eh_dono())) with check ((select privado.eh_dono()));
create policy "so dono" on public.despesas_fixas for all to authenticated using ((select privado.eh_dono())) with check ((select privado.eh_dono()));
create policy "so dono" on public.socios for all to authenticated using ((select privado.eh_dono())) with check ((select privado.eh_dono()));

-- Lançamentos: rodam com as permissões de quem chama, então valem as policies acima.
create function public.lancar_venda(p_mes date, p_cliente text, p_valor numeric, p_nf numeric, p_ticket numeric, p_obs text default null)
returns bigint language plpgsql security invoker set search_path = '' as $$
declare v_cli bigint; v_id bigint; v_nome text := upper(regexp_replace(trim(p_cliente), '\s+', ' ', 'g'));
begin
  insert into public.clientes(nome, nf_pct, ticket_pct) values (v_nome, p_nf, p_ticket) on conflict (nome) do nothing;
  select id into v_cli from public.clientes where nome = v_nome;
  insert into public.vendas(mes, cliente_id, valor, nf_pct, ticket_pct, obs)
    values (date_trunc('month', p_mes)::date, v_cli, p_valor, p_nf, p_ticket, nullif(trim(p_obs), '')) returning id into v_id;
  return v_id;
end $$;

create function public.lancar_compra(p_mes date, p_pedido integer, p_fornecedor text, p_cliente text, p_custo numeric, p_obs text default null)
returns bigint language plpgsql security invoker set search_path = '' as $$
declare v_for bigint; v_cli bigint; v_id bigint;
  v_fn text := upper(regexp_replace(trim(p_fornecedor), '\s+', ' ', 'g'));
  v_cn text := nullif(upper(regexp_replace(trim(coalesce(p_cliente, '')), '\s+', ' ', 'g')), '');
begin
  insert into public.fornecedores(nome) values (v_fn) on conflict (nome) do nothing;
  select id into v_for from public.fornecedores where nome = v_fn;
  if v_cn is not null then
    insert into public.clientes(nome) values (v_cn) on conflict (nome) do nothing;
    select id into v_cli from public.clientes where nome = v_cn;
  end if;
  insert into public.compras(mes, pedido, fornecedor_id, cliente_id, custo, obs)
    values (date_trunc('month', p_mes)::date, p_pedido, v_for, v_cli, p_custo, nullif(trim(p_obs), '')) returning id into v_id;
  return v_id;
end $$;
revoke all on function public.lancar_venda(date,text,numeric,numeric,numeric,text) from public, anon;
revoke all on function public.lancar_compra(date,integer,text,text,numeric,text) from public, anon;
grant execute on function public.lancar_venda(date,text,numeric,numeric,numeric,text) to authenticated;
grant execute on function public.lancar_compra(date,integer,text,text,numeric,text) to authenticated;
