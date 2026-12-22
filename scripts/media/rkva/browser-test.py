#!/usr/bin/env python3
# browser-test.py <binary> <tag> [--secs N] [extra browser flags...] ; runs as the desktop user
import sys,os,json,time,subprocess,urllib.request,re,shutil
import websocket
binary,tag=sys.argv[1:3]; extra=sys.argv[3:]
secs=5
if extra[:1]==['--secs']: secs=int(extra[1]); extra=extra[2:]
unit='brtest-'+tag; prof=f'/home/rpardini/.cache/{unit}'; log=f'/home/rpardini/{unit}.rkva.log'
attach=bool(os.environ.get('ATTACH'))  # use the browser that already listens on :9222
if not attach: shutil.rmtree(prof,ignore_errors=True)
if os.path.exists(log): os.unlink(log)
if not attach: subprocess.run(['systemctl','--user','stop',unit],stderr=subprocess.DEVNULL)
if not attach: subprocess.run(['systemd-run','--user','--collect','-q','--unit='+unit,'--setenv=RK_VAAPI_LOG='+log,binary,'--user-data-dir='+prof,
 '--remote-debugging-port=9222','--remote-allow-origins=*','--no-first-run','--no-default-browser-check','--password-store=basic',
 '--autoplay-policy=no-user-gesture-required','--start-maximized',*extra,'about:blank'],check=True)
def get(p):
    return json.load(urllib.request.urlopen('http://127.0.0.1:9222'+p,timeout=5))
for i in range(60):
    try: tabs=[t for t in get('/json') if t['type']=='page']; assert tabs; break
    except Exception: time.sleep(.5)
class C:
    def __init__(s,u): s.w=websocket.create_connection(u,timeout=20); s.n=0; s.ev=[]
    def __call__(s,m,**p):
        s.n+=1; s.w.send(json.dumps(dict(id=s.n,method=m,params=p)))
        while True:
            r=json.loads(s.w.recv())
            if r.get('id')==s.n:
                if 'error' in r: raise RuntimeError(r['error'])
                return r['result']
            s.ev.append(r)
b=C(get('/json/version')['webSocketDebuggerUrl']); v=b('Browser.getVersion')['product']
g=b('SystemInfo.getInfo')['gpu']
print('##',tag,v,extra); print('GL:',g['auxAttributes'].get('glRenderer'),'| video_decode:',g['featureStatus'].get('video_decode'),'| compositing:',g['featureStatus'].get('gpu_compositing'))
print('hw profiles:',sorted({d['profile'] for d in g['videoDecoding']}))
c=C(tabs[0]['webSocketDebuggerUrl']); c('Page.enable')
def irq():
    r={}
    for l in open('/proc/interrupts'):
        if re.search(r'rkvdec|av1d',l): r['av1d' if 'av1d' in l else 'rkvdec']=r.get('av1d' if 'av1d' in l else 'rkvdec',0)+sum(int(x) for x in l.split()[1:1+os.cpu_count()])
    return r
def cpu():
    f=[int(x) for x in open('/proc/stat').readline().split()[1:9]]; return (sum(f)-f[3]-f[4])*10**7  # system-wide busy, ns (100 = one core)
def ev(e): return c('Runtime.evaluate',expression=e,awaitPromise=True,returnByValue=True)['result'].get('value')
clips=os.environ['CLIPS'].split() if os.environ.get('CLIPS') else ['h264-1080.mp4','h264-2160.mp4','hevc-1080.mp4','hevc-2160.mp4','hevc10-1080.mp4','vp9-1080.webm','vp9-2160.webm','av1-1080.webm','av1-2160.webm']
for f in clips:
    c('Page.navigate',url='file:///home/rpardini/clips/blank.html'); time.sleep(.3)
    c.ev=[]; c('Media.enable')
    ev(f"document.body.innerHTML='<video id=v muted loop style=\"width:100vw;height:100vh\" src=\"{f}\"></video>';window.v=document.getElementById('v');v.play().catch(e=>0);1")
    time.sleep(1); q='JSON.stringify([v.currentTime,v.getVideoPlaybackQuality().totalVideoFrames,v.getVideoPlaybackQuality().droppedVideoFrames,v.videoWidth,v.error&&v.error.message])'
    a=json.loads(ev(q)); i0=irq(); c0=cpu(); t0=time.time(); time.sleep(secs)
    z=json.loads(ev(q)); dt=time.time()-t0; i1=irq(); c1=cpu()
    pr={}
    for e in c.ev:
        if e.get('method')=='Media.playerPropertiesChanged':
            for x in e['params']['properties']: pr[x['name']]=x['value']
    print(f"{f:16} dec={pr.get('kVideoDecoderName')} hw={pr.get('kIsPlatformVideoDecoder')} t={z[0]-a[0]:.1f}/{dt:.1f}s frames={z[1]-a[1]} drop={z[2]-a[2]} (startup {a[2]}) irq={ {k:i1[k]-i0[k] for k in i1} } cpu={(c1-c0)/dt/1e7:.0f}% err={z[4]}",flush=True)
    if os.environ.get('SHOT'):
        import base64; open(f'/home/rpardini/{unit}-{f}.png','wb').write(base64.b64decode(c('Page.captureScreenshot')['data']))
    c('Media.disable')
if not attach: subprocess.run(['systemctl','--user','stop',unit])
