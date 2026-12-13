# Lab FortiGate: SD-WAN + BGP monitorado com Zabbix e Grafana

Laboratório no **EVE-NG** com dois FortiGates independentes, cada um ligado a um provedor (ISP) simulado por MikroTik. Os firewalls trocam rotas por **eBGP**, usam **SD-WAN** para escolher o melhor caminho até a "internet" e são monitorados pelo **Zabbix**, com painéis no **Grafana**.

![Dashboard no Grafana](docs/imagens/grafana-dashboard.png)

*Dashboard do lab. Os cartões de cima mostram o estado do BGP e dos quatro caminhos do SD-WAN. Na captura, um dos caminhos aparece em CAIDO durante um teste de falha.*

## O que o lab demonstra

- **BGP** entre os dois FortiGates (eBGP, AS 65001 e AS 65002).
- **SD-WAN** em cada FortiGate com dois caminhos: o ISP próprio e o ISP do outro FortiGate (passando pelo link entre eles).
- **Failover** automático quando um ISP cai ou perde qualidade (SLA de latência, jitter e perda).
- **Monitoramento** de estado do BGP e do SD-WAN via SNMP no Zabbix, com dashboard no Grafana.

> Não há HA (FGCP). Os dois FortiGates são equipamentos separados, cada um com a sua configuração e o seu AS.

## Topologia

```mermaid
flowchart TB
    subgraph ISPs["Provedores (MikroTik)"]
        ISP1["ISP1<br/>10.10.1.1/30"]
        ISP2["ISP2<br/>10.10.2.1/30"]
    end

    FGT1["FGT-01<br/>AS 65001"]
    FGT2["FGT-02<br/>AS 65002"]

    ISP1 ---|"port3 · 10.10.1.0/30"| FGT1
    ISP2 ---|"port3 · 10.10.2.0/30"| FGT2
    FGT1 ---|"port1 · 10.10.12.0/30 · eBGP"| FGT2

    GER(("Rede de<br/>gerência"))
    FGT1 ---|port2| GER
    FGT2 ---|port2| GER

    GER --- ZBX["Zabbix + Grafana<br/>(Ubuntu Server)"]
    GER -.- FMG["FortiManager<br/>(planejado)"]
    GER -.- FAZ["FortiAnalyzer<br/>(planejado)"]
```

As linhas tracejadas são equipamentos que já estão no desenho do EVE-NG, mas ainda não foram configurados neste lab. Veja [Próximos passos](#próximos-passos).

Como cada FortiGate enxerga a "internet":

| Membro SD-WAN | Interface | Caminho |
|---|---|---|
| 1 | `port3` | direto para o ISP do próprio FortiGate |
| 2 | `port1` | pelo outro FortiGate, que sai pelo ISP dele |

- Um **health-check** (`HC_INTERNET`) faz ping em `198.51.100.100` por cada membro. Esse IP é um loopback configurado nos dois MikroTiks, simulando a internet.
- A regra `INTERNET` escolhe o membro por **SLA** (latência 150 ms, jitter 30 ms, perda 5%).
- A regra `FROM_PEER` manda o tráfego que chega pela `port1` direto para o ISP local. Isso evita laço entre os dois firewalls.
- Uma política `WAN-TRANSIT-NAT` com NAT permite que o tráfego do outro FortiGate saia pelo ISP.

## Versões

| Equipamento | Função | Versão |
|---|---|---|
| FortiGate-VM (x2) | Firewall, BGP e SD-WAN (licença Trial) | FortiOS 7.2.4 |
| MikroTik CHR (x2) | ISPs simulados | RouterOS 7.7 |
| Ubuntu Server | Host do monitoramento | 18.04 |
| Docker / Compose | Containers | 20.10.21 / v2.29.7 |
| Zabbix | Monitoramento | 7.0 (imagem `ubuntu-7.0-latest`) |
| PostgreSQL | Banco do Zabbix | 16 |
| Grafana OSS | Dashboards | imagem `latest` + plugin `alexanderzobnin-zabbix-app` |
| EVE-NG | Plataforma do lab | _preencher_ |

## Endereçamento

**Links ponto a ponto**

| Link | Rede | Lado A | Lado B |
|---|---|---|---|
| ISP1 ↔ FGT-01 | `10.10.1.0/30` | ISP1 `.1` (ether1) | FGT-01 `.2` (port3) |
| ISP2 ↔ FGT-02 | `10.10.2.0/30` | ISP2 `.1` (ether1) | FGT-02 `.2` (port3) |
| FGT-01 ↔ FGT-02 | `10.10.12.0/30` | FGT-01 `.1` (port1) | FGT-02 `.2` (port1) |

**BGP**

| FortiGate | AS | Router ID | Vizinho | Anuncia |
|---|---|---|---|---|
| FGT-01 | 65001 | 1.1.1.1 | 10.10.12.2 (AS 65002) | `10.10.1.0/30` |
| FGT-02 | 65002 | 2.2.2.2 | 10.10.12.1 (AS 65001) | `10.10.2.0/30` |

**Internet simulada:** `198.51.100.100/32`, loopback (`lo-internet`) configurada nos dois MikroTiks. É o alvo do health-check.

**Gerência (`port2`):** os dois FortiGates e o Zabbix ficam na mesma rede de gerência, ligada a uma cloud do EVE-NG. O FortiManager e o FortiAnalyzer vão entrar nessa mesma rede quando forem implementados. Neste lab, FGT-01 usa `192.168.58.141` e FGT-02 usa `192.168.58.143`. Os MikroTiks não têm rede de gerência e são configurados pelo console do EVE-NG.

**Mapa de portas (igual nos dois FortiGates)**

| Porta | Uso |
|---|---|
| `port1` | link com o outro FortiGate (BGP e membro 2 do SD-WAN) |
| `port2` | gerência (SNMP e acesso ao FortiGate) |
| `port3` | ISP (membro 1 do SD-WAN) |

## Estrutura do repositório

```
.
├── fortigate/
│   ├── FGT-01.conf          # configuração do FGT-01 (colar na CLI)
│   └── FGT-02.conf          # configuração do FGT-02 (colar na CLI)
├── mikrotik/
│   ├── ISP1.rsc             # RouterOS 7.7 (colar no console)
│   └── ISP2.rsc
├── monitoramento/
│   ├── docker-compose.yml                           # Zabbix + PostgreSQL + Grafana
│   ├── zabbix-template-fortigate-bgp-sdwan.yaml     # template com BGP e SD-WAN
│   └── grafana-dashboard.json                       # dashboard para importar
└── docs/imagens/
```

## Como reproduzir

**1. MikroTiks.** No console de cada ISP no EVE-NG, cole o conteúdo de `mikrotik/ISP1.rsc` e `mikrotik/ISP2.rsc`. O primeiro login é `admin` com senha em branco.

**2. FortiGates.** Os arquivos `.conf` são trechos de CLI, **não** são backups. Não use a opção de restaurar configuração pela GUI. Abra o console do EVE-NG (ou SSH) e cole o conteúdo de `fortigate/FGT-01.conf` e `fortigate/FGT-02.conf`. Se o terminal engasgar, cole em blocos.

Antes de colar, ajuste no bloco SNMP o IP `192.168.100.10` para o IP real da VM do Zabbix.

**3. Zabbix e Grafana.** Na VM Ubuntu, com Docker e o plugin do Compose instalados:

```bash
cd monitoramento
docker compose up -d
```

- Zabbix: `http://<IP_DA_VM>:8080` (`Admin` / `zabbix`)
- Grafana: `http://<IP_DA_VM>:3000` (`admin` / `admin`)

**4. Zabbix.**
1. Importe `zabbix-template-fortigate-bgp-sdwan.yaml` em **Data collection > Templates > Import**.
2. Crie um host para cada FortiGate, com interface SNMP v2c, community `lab-zabbix` e o IP da `port2`.
3. Vincule os templates `FortiGate by SNMP` e `Lab FortiGate BGP e SD-WAN by SNMP`.

**5. Grafana.**
1. Ative o plugin *Zabbix* em **Administration > Plugins**.
2. Crie o data source Zabbix com URL `http://zabbix-web:8080/api_jsonrpc.php`, usuário `Admin` e a senha do Zabbix.
3. Importe `grafana-dashboard.json` em **Dashboards > New > Import** e selecione o data source.

## Como testar

No FortiGate:

```
get router info bgp summary
diagnose sys sdwan health-check
diagnose sys sdwan service
```

| Teste | Como fazer | Resultado esperado |
|---|---|---|
| BGP | `get router info bgp summary` | vizinho `Established`, 1 prefixo recebido |
| SD-WAN | `diagnose sys sdwan health-check` | os dois membros `alive` |
| Queda do ISP1 | no ISP1: `/interface disable ether1` | membro `port3` cai e o tráfego vai pelo outro FortiGate |
| Perda de pacotes | no ISP1: `/ip firewall filter enable [find comment=demo-perda]` | 30% de perda viola o SLA de 5% e o tráfego sai do membro 1 |
| SNMP (da VM) | `snmpwalk -v2c -c lab-zabbix <IP_PORT2> 1.3.6.1.2.1.15.3.1.2` | valor `6` (Established) |

Para desfazer: `/interface enable ether1` e `/ip firewall filter disable [find comment=demo-perda]`.

## O que o Zabbix monitora

| Dado | OID | Observação |
|---|---|---|
| Estado do health-check | `1.3.6.1.4.1.12356.101.4.9.2.1.4` | 0 = vivo, 1 = caído |
| Latência, jitter, perda | `...9.2.1.5`, `.6`, `.9` | vêm como texto, o item é do tipo float |
| Estado do vizinho BGP | `1.3.6.1.2.1.15.3.1.2` | 6 = Established |
| Tempo em Established | `1.3.6.1.2.1.15.3.1.16` | em segundos |

### Alertas

O template também cria gatilhos: health-check caído, latência média acima de 150 ms, perda acima de 5% e sessão BGP fora de Established.

![Alertas no Zabbix](docs/imagens/zabbix-problemas.png)

*Alertas do Zabbix durante um teste de falha: sessão BGP fora de Established, caminho do SD-WAN caído e perda de pacotes acima do SLA.*

O template oficial *FortiGate by SNMP* não tem itens de BGP. Por isso o template deste repositório faz a descoberta automática dos health-checks do SD-WAN e dos vizinhos BGP.

## Problemas encontrados

- **Licença Trial do FortiGate-VM:** só foram utilizáveis `port1` a `port3`. A `port4` não existe, e criá-la dá o erro `Attribute 'vdom' MUST be set`. Por isso o ISP ficou na `port3`.
- **Nome de health-check:** hífen é rejeitado no FortiOS 7.2.4 (`char(-) is reserved`). Usei `HC_INTERNET` e `FROM_PEER`.
- **Arquivo `.conf` na GUI:** dá `Invalid configuration file or password required`, porque é CLI e não backup.
- **Vizinho BGP fantasma (`10.0.0.1`, Idle):** sobra de configuração de outro lab no mesmo FortiGate. Removido com `delete "10.0.0.1"` em `config router bgp > config neighbor`.
- **Ubuntu 18.04:** não tem o pacote `docker-compose-v2`. O plugin do Compose foi baixado manualmente do GitHub. O 18.04 está fora de suporte, e uma VM 22.04 ou 24.04 é mais recomendada.

## Próximos passos

O lab foi pensado para crescer. O que está planejado, ainda **não implementado**:

- **FortiManager:** gerenciar os dois FortiGates de forma centralizada (adicionar os dispositivos, templates e políticas).
- **FortiAnalyzer:** receber os logs dos FortiGates e usar o monitor de SD-WAN dele para comparar com os painéis do Grafana.
- Mais testes de falha e de SLA, e alertas do Zabbix (por exemplo, notificação quando o BGP cair).

## Aviso de segurança

Este é um laboratório. A community SNMP (`lab-zabbix`), as senhas padrão do Zabbix e do Grafana e a senha do banco no `docker-compose.yml` **não devem** ser usadas fora do lab. Troque tudo se for reaproveitar.
