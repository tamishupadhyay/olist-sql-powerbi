-- 08_states_lookup.sql
/*
Reference table of Brazil's 27 state codes, official names and regions (typed in from IBGE, not from the Olist data).
Used to show full state names and regions in the analysis and dashboard.
*/

/*
Source: IBGE (Instituto Brasileiro de Geografia e Estatística), Quadro Geográfico de Referência
  - Unidades da Federação: https://www.ibge.gov.br/apps/quadrogeografico/pdf/qg_2024_020_UF.pdf
  - Grandes Regiões:       https://www.ibge.gov.br/apps/quadrogeografico/pdf/qg_2024_010_GrandReg.pdf
Region names translated from Portuguese (Norte, Nordeste, Centro-Oeste, Sudeste, Sul).
*/

-- creating a states lookup table

drop table if exists states;

create table states
(
        state_code varchar(2) primary key,
        state_name text not null,
        region     text not null
);

select * from states;

--inserting values into 'states' table from Brazil's official documents

insert into states (state_code, state_name, region) values
        ('AC','Acre','North'),
        ('AP','Amapá','North'),
        ('AM', 'Amazonas','North'),
        ('PA','Pará','North'),
        ('RO','Rondônia','North'),
        ('RR','Roraima','North'),
        ('TO','Tocantins','North'),
        ('AL','Alagoas','Northeast'),
        ('BA','Bahia','Northeast'),
        ('CE','Ceará','Northeast'),
        ('MA','Maranhão','Northeast'),
        ('PB','Paraíba','Northeast'),
        ('PE','Pernambuco','Northeast'),
        ('PI','Piauí','Northeast'),
        ('RN','Rio Grande do Norte','Northeast'),
        ('SE','Sergipe','Northeast'),
        ('DF','Distrito Federal','Central-West'),
        ('GO','Goiás','Central-West'),
        ('MT','Mato Grosso','Central-West'),
        ('MS','Mato Grosso do Sul','Central-West'),
        ('ES','Espírito Santo','Southeast'),
        ('MG','Minas Gerais','Southeast'),
        ('RJ','Rio de Janeiro','Southeast'),
        ('SP','São Paulo','Southeast'),
        ('PR','Paraná','South'),
        ('RS','Rio Grande do Sul','South'),
        ('SC','Santa Catarina','South');

select*from states;

--verifying with our sellers and customers tables

select
*
from customers c
left join states s on s.state_code=c.customer_state
where s.state_code is null;


select
*
from sellers sl
left join states st on st.state_code=sl.seller_state
where st.state_code is null;

/*
Findings-
1.	The states table holds 27 rows (26 states + Distrito Federal).
2.	Both checks returned 0 rows: every customer_state and seller_state has a matching state_code.
	The states table can be joined safely in the analysis and views.
*/