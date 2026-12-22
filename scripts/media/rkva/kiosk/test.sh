#!/bin/bash
cd /root/kiosk || exit 1; mkdir -p /usr/local/bin; install -D -m755 kiosk-chrome /usr/libexec/kiosk-chrome && cp kiosk-chrome.service /etc/systemd/system/
id kiosk >/dev/null 2>&1 || useradd --system --create-home --home-dir /var/lib/kiosk --shell /usr/sbin/nologin --groups video,render,audio,input kiosk
D='--remote-debugging-port=9222 --remote-allow-origins=*'
echo "KIOSK_FLAGS=\"$D\"" > /etc/default/kiosk-chrome
systemctl daemon-reload; systemctl stop sddm; systemctl restart kiosk-chrome; sleep 8
st() { echo "$1: $(systemctl is-active kiosk-chrome) restarts=$(systemctl show kiosk-chrome -p NRestarts --value) cage=$(pgrep -u kiosk -x cage) page=$(curl -s -m 3 http://127.0.0.1:9222/json | jq -r '[.[]|select(.type=="page")][0]|"\(.title) \(.url)"')"; }
st landing; [ "$(systemctl is-active kiosk-chrome)" = active ] || { journalctl -u kiosk-chrome -n 15 --no-pager; exit 1; }
python3 - <<'PY'
import json,base64,urllib.request,websocket
t=[x for x in json.load(urllib.request.urlopen('http://127.0.0.1:9222/json')) if x['type']=='page'][0]
w=websocket.create_connection(t['webSocketDebuggerUrl']); w.send(json.dumps(dict(id=1,method='Page.captureScreenshot')))
open('/root/kiosk/landing.png','wb').write(base64.b64decode(json.loads(w.recv())['result']['data']))
PY
echo "-- sound"; runuser -u kiosk -- env XDG_RUNTIME_DIR=/run/user/$(id -u kiosk) wpctl status 2>&1 | sed -n '/Sinks/,/Sources/p'
echo "-- HDMI unplugged (forced off), then back"; echo off > /sys/class/drm/card0-HDMI-A-1/status; sleep 6; st off; echo detect > /sys/class/drm/card0-HDMI-A-1/status; sleep 7; st on
cat /sys/class/drm/card0-HDMI-A-1/{status,enabled}
echo "-- start with no display"; systemctl stop kiosk-chrome; echo off > /sys/class/drm/card0-HDMI-A-1/status; systemctl start kiosk-chrome; sleep 6; st headless; echo detect > /sys/class/drm/card0-HDMI-A-1/status; sleep 6; st display-added; cat /sys/class/drm/card0-HDMI-A-1/enabled
echo "-- Chrome killed"; pkill -9 -u kiosk -f 'user-data-dir' ; sleep 8; st killed
echo "-- site down at start, then up"; echo "KIOSK_URL=http://127.0.0.1:8099/" >> /etc/default/kiosk-chrome; systemctl restart kiosk-chrome; sleep 7; st down
mkdir -p www; echo '<title>SITE IS UP</title>hello' > www/index.html; (cd www; timeout 40 python3 -m http.server 8099 >/dev/null 2>&1 &) ; for i in 5 10 15 20; do sleep 5; st "up+${i}s"; done
journalctl -u kiosk-chrome -b --no-pager | grep -vE 'pam_unix|systemd\[1\]|chrome\[|ERROR:' | tail -8 | cut -c1-200
