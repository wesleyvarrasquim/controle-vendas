create schema if not exists controle_vendas;
revoke all on schema controle_vendas from public, anon, authenticated;

create table controle_vendas.clientes(
  id bigint generated always as identity primary key,
  nome text not null unique check (nome = upper(trim(nome)) and nome <> ''),
  nf_pct numeric(5,2) not null default 20,
  ticket_pct numeric(5,2) not null default 7,
  criado_em timestamptz not null default now());

create table controle_vendas.fornecedores(
  id bigint generated always as identity primary key,
  nome text not null unique check (nome = upper(trim(nome)) and nome <> ''),
  criado_em timestamptz not null default now());

create table controle_vendas.vendas(
  id bigint generated always as identity primary key,
  mes date not null check (extract(day from mes)=1),
  cliente_id bigint not null references controle_vendas.clientes(id),
  valor numeric(12,2) not null,
  nf_pct numeric(5,2) not null,
  ticket_pct numeric(5,2) not null,
  obs text,
  criado_em timestamptz not null default now());

create table controle_vendas.compras(
  id bigint generated always as identity primary key,
  mes date not null check (extract(day from mes)=1),
  pedido integer,
  fornecedor_id bigint not null references controle_vendas.fornecedores(id),
  cliente_id bigint references controle_vendas.clientes(id),
  custo numeric(12,2) not null,
  obs text,
  criado_em timestamptz not null default now());

create table controle_vendas.despesas_fixas(
  id bigint generated always as identity primary key,
  mes date not null check (extract(day from mes)=1),
  descricao text not null,
  valor numeric(12,2) not null,
  unique (mes, descricao));

create table controle_vendas.socios(
  id bigint generated always as identity primary key,
  nome text not null,
  pct numeric(5,2) not null check (pct between 0 and 100));

create index on controle_vendas.vendas(mes);
create index on controle_vendas.vendas(cliente_id);
create index on controle_vendas.compras(mes);
create index on controle_vendas.compras(pedido);
create index on controle_vendas.compras(fornecedor_id);
create index on controle_vendas.compras(cliente_id);

create view controle_vendas.fechamento with (security_invoker = true) as
with m as (
  select mes from controle_vendas.vendas union
  select mes from controle_vendas.compras union
  select mes from controle_vendas.despesas_fixas),
v as (select mes, sum(valor) bruto, sum(valor*nf_pct/100) nf, sum(valor*ticket_pct/100) ticket, count(*) qtd
      from controle_vendas.vendas group by mes),
c as (select mes, sum(custo) custo, count(*) qtd from controle_vendas.compras group by mes),
f as (select mes, sum(valor) fixas from controle_vendas.despesas_fixas group by mes)
select m.mes,
  coalesce(v.bruto,0) vendas_brutas, round(coalesce(v.nf,0),2) nf, round(coalesce(v.ticket,0),2) ticket,
  coalesce(c.custo,0) custo, coalesce(f.fixas,0) despesas_fixas,
  round(coalesce(v.bruto,0)-coalesce(v.nf,0)-coalesce(v.ticket,0)-coalesce(c.custo,0)-coalesce(f.fixas,0),2) liquido,
  coalesce(v.qtd,0) qtd_vendas, coalesce(c.qtd,0) qtd_compras
from m left join v using(mes) left join c using(mes) left join f using(mes);

alter table controle_vendas.clientes enable row level security;
alter table controle_vendas.fornecedores enable row level security;
alter table controle_vendas.vendas enable row level security;
alter table controle_vendas.compras enable row level security;
alter table controle_vendas.despesas_fixas enable row level security;
alter table controle_vendas.socios enable row level security;
revoke all on all tables in schema controle_vendas from public, anon, authenticated;

insert into controle_vendas.socios(nome,pct) values ('Sócio 1',50),('Sócio 2',50);
