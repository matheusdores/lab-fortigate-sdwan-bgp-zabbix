# ============================================================
# ISP2 - MikroTik CHR RouterOS 7.7 - cole no console do EVE-NG
# Primeiro login: usuario admin, senha em branco (o CHR pede para trocar).
# ============================================================

/system identity set name=ISP2

# Limpa o que o config padrao possa ter deixado no ether1
/ip dhcp-client remove [find]
/ip address remove [find interface=ether1]

# Link com o FGT-02 (port3)
/ip address add address=10.10.2.1/30 interface=ether1 comment="link FGT-02 port3"

# "Internet" simulada: loopback que o SD-WAN usa como alvo do health-check
/interface bridge add name=lo-internet comment="internet simulada"
/ip address add address=198.51.100.100/32 interface=lo-internet comment="alvo health-check"

# DEMO de perda de pacote (desligada). Para ligar:
#   /ip firewall filter enable [find comment=demo-perda]
# Para desligar:
#   /ip firewall filter disable [find comment=demo-perda]
/ip firewall filter add chain=input protocol=icmp dst-address=198.51.100.100 random=30 action=drop disabled=yes comment=demo-perda

# DEMO de queda do link (derruba o ISP2 inteiro):
#   /interface disable ether1
#   /interface enable ether1

# ---------- Validacao ----------
# /ip address print
# /ping 10.10.2.2 count=3
