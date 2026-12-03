// Fake Creo.js bridge for testing release-package.html outside Creo (Playwright addInitScript / jsdom beforeParse).
// Simulates drawings, models, workspace lists and result files (window.__rp[token]) for the page's macros.
// Fake Creo.js bridge for screenshots: drawings, models, results set directly in window.__rp
(function(){
  const sleep=(ms)=>new Promise(r=>setTimeout(r,ms));
  const D={
    'dwg-1001-bracket-main':{sheets:2,rev:{value:'1',source:'DRAWING_REV'},models:[{key:'pcb.prt',name:'DEMO-PCB-50',type:'Part'},{key:'guide.prt',name:'DEMO_GUIDE_4X10',type:'Part'},{key:'bracket.asm',name:'BRACKET-ASM-1001',type:'Assembly'}]},
    'dwg-1002-bracket-sub':{sheets:2,rev:{value:'1.0',source:'DRAWING_REV'},models:[{key:'s.prt',name:'SCREW-M4',type:'Part'}]},
    'dwg-2001-cover':{sheets:1,rev:null,revHint:'DRAWING_REV is not set on this drawing (Windchill: PTC_WM_REVISION = B)',models:[{key:'cover.prt',name:'DWG-2001-COVER',type:'Part'}]},
    'dwg-3001-frame':{sheets:3,rev:{value:'C',source:'DRAWING_REV'},models:[{key:'a.asm',name:'FRAME-ASM-3001',type:'Assembly'}]},
    'dwg-4001-clip':{sheets:1,rev:{value:'A',source:'DRAWING_REV'},models:[]},
  };
  const names=Object.keys(D).map(n=>n.toUpperCase()).concat(['DWG-1003-BRACKET-TOP','DWG-1004-COVER','DWG-5001-HOUSING','DWG-5002-LID','DWG-2002-PANEL']);
  const solids=['DEMO-PCB-50','DEMO_GUIDE_4X10','SCREW-M4','DWG-2001-COVER','DWG-5001-HOUSING','DWG-5002-LID','WASHER-M3','PIN-2X8'].map(n=>({name:n,type:'prt',src:['ws']})).concat([{name:'BRACKET-ASM-1001',type:'asm',src:['ws','ses']},{name:'FRAME-ASM-3001',type:'asm',src:['ws']}]);
  const mode=window.__FAKE_MODE||{};
  window.CreoJS={
    ping:async()=>({ok:true}),
    getReleaseContext:async()=>{ const n='dwg-1001-bracket-main'; const d=D[n]; return {ok:true,sheets:d.sheets,drawing:{name:n.toUpperCase(),fileBase:n},models:d.models,rev:mode.noRev?null:d.rev,revHint:'DRAWING_REV is not set on this drawing',workingDirectory:'C:\\Users\\demo\\Documents\\Release\\'}; },
    getSessionInfo:async()=>({ok:true,workingDirectory:'C:\\Users\\demo\\Documents\\Release\\',windows:1}),
    listWorkspace:async(kind)=>{ await sleep(200); return kind==='solid'?{ok:true,items:solids,sources:[{id:'ws',label:'Workspace DEMO-WS',count:10}]}:{ok:true,items:names.sort().map(n=>({name:n,type:'drw',src:['ws']})),sources:[{id:'ws',label:'Workspace DEMO-WS',count:10}]}; },
    prescanDrawing:async(n)=>{ await sleep(150); const d=D[n]; if(!d) return {ok:false,error:'XToolkitNotFound: '+n}; return {ok:true,sheets:d.sheets,drawing:{name:n.toUpperCase(),fileBase:n},models:d.models,rev:d.rev,revHint:d.revHint||''}; },
    openDrawingForBatch:async(n)=>{ await sleep(200); return {ok:true,wasOpen:false,active:true,activeName:n,windowsBefore:1,windowsAfter:2}; },
    activeDrawingIs:async(n)=>({active:true,activeName:n}),
    countWindows:async()=>({count:1}),
    exportSteps:async(keys,n)=>{ await sleep(200); const d=D[n||'dwg-1001-bracket-main']; return {ok:true,results:keys.map(k=>{const m=d.models.find(x=>x.key===k); const bad=m.name==='DEMO-PCB-50'; return bad?{key:k,name:m.name,file:m.name.toLowerCase()+'.stp',ok:false,error:'Geometry export failed'}:{key:k,name:m.name,file:m.name.toLowerCase()+'.stp',ok:true};})}; },
    exportStepModel:async(n,t)=>{ await sleep(150); if(n==='pin-2x8') return {ok:false,name:'PIN-2X8',error:'Not found in the workspace, working folder or session'}; return {ok:true,name:n.toUpperCase(),file:n+'.stp',type:t||'prt'}; },
    queueMacro:async(m)=>{ window.__macros=(window.__macros||[]).concat([m]); const tok=(m.match(/-Token '([^']+)'/)||[])[1]; if(!tok) return {queued:true};
      setTimeout(()=>{ window.__rp=window.__rp||{}; const mode=(m.match(/-Mode (Finish|Collect)/)||[])[1]; const drw=(m.match(/-Drawing '([^']+)'/)||[])[1];
        if(mode==='Finish'){ const steps=((m.match(/-Steps '([^']*)'/)||[])[1]||'').split(',').filter(Boolean).map(s=>s.toUpperCase()); const sheets=+(m.match(/-Sheets '(\d+)'/)||[0,0])[1]; const pkg=(m.match(/-Package '([^']+)'/)||[])[1];
          const probs=[]; if(drw==='dwg-3001-frame') probs.push('DXF - only 1 of 3 sheets exported'); const failed=((m.match(/-Failed '([^']*)'/)||[])[1]||'').split(',').filter(Boolean); failed.forEach(f=>probs.push(f+'.STP - export failed in Creo'));
          window.__rp[tok]={ok:true,zip:pkg+'.ZIP',files:[drw.toUpperCase()+'.PDF',drw.toUpperCase()+'.DXF'].concat(steps),problems:probs}; }
        else { const steps=((m.match(/-Steps '([^']*)'/)||[])[1]||'').split(',').filter(Boolean).map(s=>s.toUpperCase()); const files=drw?[drw.toUpperCase()+'.PDF']:steps; window.__rp[tok]={ok:true,folder:'X',files:files,problems:[]}; }
      }, 300); return {queued:true}; },
    chooseWorkingDirectory:async()=>({ok:false,cancelled:true}),
    pickListFile:async()=>({ok:false,cancelled:true}),
  };
})();
