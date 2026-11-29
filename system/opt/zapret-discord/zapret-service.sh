#!/bin/bash
set -e

BASE_DIR="/opt/zapret-discord"
BIN="$BASE_DIR/bin"
LISTS="$BASE_DIR/lists"
QNUM=200

setup_rules() {
  echo "Applying NFQUEUE firewall rules..."
  # Clean existing first
  remove_rules 2>/dev/null || true

  iptables -I OUTPUT ! -o singbox_tun -p tcp -m multiport --dports 80,443,2053,2083,2087,2096,8443 -j NFQUEUE --queue-num $QNUM --queue-bypass
  iptables -I OUTPUT ! -o singbox_tun -p udp -m multiport --dports 443,19294:19344,50000:50100 -j NFQUEUE --queue-num $QNUM --queue-bypass
  ip6tables -I OUTPUT ! -o singbox_tun -p tcp -m multiport --dports 80,443,2053,2083,2087,2096,8443 -j NFQUEUE --queue-num $QNUM --queue-bypass 2>/dev/null || true
  ip6tables -I OUTPUT ! -o singbox_tun -p udp -m multiport --dports 443,19294:19344,50000:50100 -j NFQUEUE --queue-num $QNUM --queue-bypass 2>/dev/null || true
}

remove_rules() {
  echo "Removing NFQUEUE firewall rules..."
  iptables -D OUTPUT ! -o singbox_tun -p tcp -m multiport --dports 80,443,2053,2083,2087,2096,8443 -j NFQUEUE --queue-num $QNUM --queue-bypass 2>/dev/null || true
  iptables -D OUTPUT ! -o singbox_tun -p udp -m multiport --dports 443,19294:19344,50000:50100 -j NFQUEUE --queue-num $QNUM --queue-bypass 2>/dev/null || true
  ip6tables -D OUTPUT ! -o singbox_tun -p tcp -m multiport --dports 80,443,2053,2083,2087,2096,8443 -j NFQUEUE --queue-num $QNUM --queue-bypass 2>/dev/null || true
  ip6tables -D OUTPUT ! -o singbox_tun -p udp -m multiport --dports 443,19294:19344,50000:50100 -j NFQUEUE --queue-num $QNUM --queue-bypass 2>/dev/null || true
}

case "${1:-start}" in
  start)
    setup_rules

    trap 'remove_rules; exit 0' SIGINT SIGTERM SIGHUP

    echo "Starting nfqws (Preset ALT 11)..."
    exec "$BIN/nfqws" --qnum=$QNUM \
      --filter-udp=443 --hostlist="$LISTS/list-general.txt" --hostlist="$LISTS/list-general-user.txt" --hostlist-exclude="$LISTS/list-exclude.txt" --hostlist-exclude="$LISTS/list-exclude-user.txt" --ipset-exclude="$LISTS/ipset-exclude.txt" --ipset-exclude="$LISTS/ipset-exclude-user.txt" --dpi-desync=fake --dpi-desync-repeats=11 --dpi-desync-fake-quic="$BIN/quic_initial_www_google_com.bin" --new \
      --filter-udp=19294-19344,50000-50100 --filter-l7=discord,stun --dpi-desync=fake --dpi-desync-fake-discord="$BIN/ACTIVE_DISCORD_UDP.bin" --dpi-desync-fake-stun="$BIN/ACTIVE_DISCORD_UDP.bin" --dpi-desync-repeats=6 --new \
      --filter-tcp=2053,2083,2087,2096,8443 --hostlist-domains=discord.media --dpi-desync=fake,multisplit --dpi-desync-split-seqovl=681 --dpi-desync-split-pos=1 --dpi-desync-fooling=ts --dpi-desync-repeats=8 --dpi-desync-split-seqovl-pattern="$BIN/tls_clienthello_www_google_com.bin" --dpi-desync-fake-tls="$BIN/tls_clienthello_www_google_com.bin" --new \
      --filter-tcp=443 --hostlist="$LISTS/list-google.txt" --ip-id=zero --dpi-desync=fake,multisplit --dpi-desync-split-seqovl=681 --dpi-desync-split-pos=1 --dpi-desync-fooling=ts --dpi-desync-repeats=8 --dpi-desync-split-seqovl-pattern="$BIN/tls_clienthello_www_google_com.bin" --dpi-desync-fake-tls="$BIN/tls_clienthello_www_google_com.bin" --new \
      --filter-tcp=80,443 --hostlist="$LISTS/list-general.txt" --hostlist="$LISTS/list-general-user.txt" --hostlist-exclude="$LISTS/list-exclude.txt" --hostlist-exclude="$LISTS/list-exclude-user.txt" --ipset-exclude="$LISTS/ipset-exclude.txt" --ipset-exclude="$LISTS/ipset-exclude-user.txt" --dpi-desync=fake,multisplit --dpi-desync-split-seqovl=664 --dpi-desync-split-pos=1 --dpi-desync-fooling=ts --dpi-desync-repeats=8 --dpi-desync-split-seqovl-pattern="$BIN/tls_clienthello_www_sferum_ru.bin" --dpi-desync-fake-tls="$BIN/stun2.bin" --dpi-desync-fake-tls="$BIN/tls_clienthello_www_sferum_ru.bin" --dpi-desync-fake-http="$BIN/tls_clienthello_www_sferum_ru.bin" --new \
      --filter-udp=443 --ipset="$LISTS/ipset-all.txt" --hostlist-exclude="$LISTS/list-exclude.txt" --hostlist-exclude="$LISTS/list-exclude-user.txt" --ipset-exclude="$LISTS/ipset-exclude.txt" --ipset-exclude="$LISTS/ipset-exclude-user.txt" --dpi-desync=fake --dpi-desync-repeats=11 --dpi-desync-fake-quic="$BIN/quic_initial_www_google_com.bin" --new \
      --filter-tcp=80,443,8443 --ipset="$LISTS/ipset-all.txt" --hostlist-exclude="$LISTS/list-exclude.txt" --hostlist-exclude="$LISTS/list-exclude-user.txt" --ipset-exclude="$LISTS/ipset-exclude.txt" --ipset-exclude="$LISTS/ipset-exclude-user.txt" --dpi-desync=fake,multisplit --dpi-desync-split-seqovl=664 --dpi-desync-split-pos=1 --dpi-desync-fooling=ts --dpi-desync-repeats=8 --dpi-desync-split-seqovl-pattern="$BIN/tls_clienthello_www_sferum_ru.bin" --dpi-desync-fake-tls="$BIN/stun2.bin" --dpi-desync-fake-tls="$BIN/tls_clienthello_www_sferum_ru.bin" --dpi-desync-fake-http="$BIN/tls_clienthello_www_sferum_ru.bin"
    ;;
  stop)
    remove_rules
    pkill -f "$BIN/nfqws" 2>/dev/null || true
    echo "Zapret stopped."
    ;;
  status)
    if pgrep -f "$BIN/nfqws" >/dev/null; then
      echo "Zapret is RUNNING (PID: $(pgrep -f "$BIN/nfqws"))"
    else
      echo "Zapret is STOPPED"
    fi
    ;;
  *)
    echo "Usage: $0 {start|stop|status}"
    exit 1
    ;;
esac
