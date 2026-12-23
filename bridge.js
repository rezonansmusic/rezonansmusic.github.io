/* The archived app remains the sole authority for ratings and account sync. */
(()=>{
if(new URLSearchParams(location.search).has('legacy'))return;
const frame=document.createElement('iframe');frame.id='rzSocial';frame.title='Rezonans 10.0';frame.src='social.html';
Object.assign(frame.style,{position:'fixed',inset:'0',width:'100%',height:'100%',border:'0',zIndex:'500',background:'#0c1016'});
const back=document.createElement('button');back.textContent='‹ Rezonans akışına dön';Object.assign(back.style,{position:'fixed',bottom:'16px',right:'18px',zIndex:'450',background:'var(--accent)',color:'#111',fontWeight:'bold',boxShadow:'0 3px 20px #0008'});back.hidden=true;
document.body.append(back,frame);
function closeLegacy(){frame.hidden=false;frame.style.display='block';back.hidden=true;frame.contentWindow?.dispatchEvent(new Event('rzrefresh'));}
back.onclick=closeLegacy;
function openLegacy(v,opts={}){
 frame.hidden=true;frame.style.display='none';back.hidden=false;
 if(v==='account'){openAccountDialog();return;}
 if(v==='rate'){if(opts.id){const r=records.find(x=>x.id===opts.id);if(r){editRecord(r);return;}}resetEditor(opts.type==='Albüm'?'album':'song');setView('rate');if(opts.title){$('artist').value=opts.artist||'';$(opts.type==='Albüm'?'album':'song').value=opts.title;}return;}
 setView(v);
}
window.rzBridge={
 get:()=>({user:cloudUser?.id||null,ready:!cloudLoading&&(!cloudUser||cloudPrepared),client:cloudClient,records:records.map(r=>({...r,computedScore:recordScore(r)})),lists:structuredClone(playlists),legacyProfile:cloudUser&&cloudPrepared?{handle:$('accountUsername').value,name:$('accountDisplayName').value,bio:$('accountBio').value,private:!$('accountPublic').checked}:null}),
 open:openLegacy
};
$('accountDialog').addEventListener('close',()=>{if(view!=='rate')closeLegacy()});
})();
