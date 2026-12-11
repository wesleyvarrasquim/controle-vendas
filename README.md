# Controle de vendas

Sistema de controle de vendas e fechamento mensal, no lugar da planilha de fechamento.

## Como funciona

- **Site:** `index.html`, publicado pelo GitHub Pages em https://wesleyvarrasquim.github.io/controle-vendas/
- **Banco:** projeto Supabase `controle-vendas` (região São Paulo).
- **Login:** e-mail e senha pelo Supabase Auth. A primeira conta criada vira a dona do sistema (tabela `dono`), e só ela lê e grava os dados. Qualquer outra conta entra, mas não vê nada.
- **Chave no código:** só a chave *publishable* do Supabase, que é pública por natureza. Quem protege os dados são as policies de RLS.
- Os dados de vendas **não** ficam neste repositório, só no banco.

## Tabelas (esquema `public`)

| Tabela | Guarda |
|---|---|
| `clientes` | nome único, NF % e ticket % padrão |
| `fornecedores` | nome único |
| `vendas` | mês, cliente, valor, NF %, ticket %, observação |
| `compras` | mês, nº do pedido, fornecedor, cliente, custo, observação |
| `despesas_fixas` | mês, descrição, valor (ex.: custo mesa) |
| `socios` | nome e porcentagem do líquido |
| `dono` | a conta que tem acesso |
| `fechamento` (view) | por mês: vendas brutas, NF, ticket, custo, despesas fixas e líquido |

Líquido = vendas − NF − ticket − custo das compras − despesas fixas.

Funções: `lancar_venda`, `lancar_compra` (cadastram cliente/fornecedor novo sozinhas) e `reivindicar_dono`.

## Migrations

- `20261211000100_controle_vendas_schema.sql`: tabelas e view.
- `20261211000300_login_dono_e_rls.sql`: move para `public`, cria o dono, as policies e as funções de lançamento.

A importação de novembro e dezembro de 2026 foi feita direto no banco e não está aqui, para os números não ficarem públicos.
