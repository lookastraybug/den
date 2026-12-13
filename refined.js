// The selected direction: one next action, contextual logging, and guided check-ins.
function refinedFrame(s) {
  const pages={today:refinedHome,voice,receipt:receiptView,checkin,cats:catsPage,profile,history,widgets};
  const isWidget=s.page==='widgets';
  return `<article class="direction refined mobile-active" data-direction="refined"><div class="direction-top"><h2>Refined direction</h2><span>Interactive prototype</span></div><div class="phone"><div class="status-bar"><span>9:41</span><div class="island"></div><span class="status-icons">${icon('signal')}${icon('battery')}</span></div>${isWidget?'':`<header class="phone-header"><span class="app-wordmark">den</span><button class="icon-btn glass-control" data-action="settings" aria-label="Household settings">${icon('settings')}</button></header>`}<div class="scroll-body ${isWidget?'widgets-scene':''}">${pages[s.page](s)}</div>${isWidget?'':`<div class="floating-controls"><nav class="glass-nav" aria-label="Refined app navigation">${[['today','home','Today'],['cats','cat','Cats'],['history','list','History']].map(([p,i,l])=>`<button class="nav-btn ${s.page===p?'active':''}" data-action="${p}" ${s.page===p?'aria-current="page"':''}>${icon(i)}${l}</button>`).join('')}</nav><button class="glass-capture" data-action="voice" aria-label="Tell den what happened">${icon('mic')}</button></div>`}<div class="home-indicator"></div>${modal(s)}</div></article>`;
}
function refinedHome(s) {
  const latest=s.history[0];
  const allDone=s.done&&s.checked;
  return `<div class="refined-title"><div><h2 class="page-heading">Today</h2><p class="date-line">Thursday, 17 September</p></div><div class="mini-cats"><button data-action="cat" data-cat="Kaddu" aria-label="Kaddu’s profile">K</button><button data-action="cat" data-cat="Imli" aria-label="Imli’s profile">I</button></div></div>
    <section class="next-care ${s.done?'next-health':''}"><div class="next-meta"><span>${allDone?'Nothing due right now':s.done?'A little check-in':'Now · '+clockTime(s.routine.time)}</span><button class="icon-btn" data-action="${s.done?'history':'routine'}" aria-label="${s.done?'View care history':'Edit morning routine'}">${icon(s.done?'list':'settings')}</button></div><div class="next-identity"><span class="symbol">${icon(allDone?'check':s.done?'heart':'bowl')}</span><div><h3>${allDone?'All set for now.':s.done?'How is Kaddu feeling?':escapeHTML(s.routine.name)}</h3><p>${allDone?'Evening bowls at 7:30 pm':s.done?'Following her loose stool':'Kaddu & Imli'}</p></div></div>${s.done?`<p class="next-explainer">${allDone?'Morning care and today’s check-in are recorded.':'Appetite, energy, and anything you noticed. About 20 seconds.'}</p>`:`<ul class="refined-steps">${refinedStepList(s)}</ul>`}${primary(allDone?'See today’s history':s.done?'Start check-in':s.steps?'Record remaining care':completionLabel(s),allDone?'history':s.done?'checkin':s.steps?'exception':'complete')}${s.done?'':`<button class="text-button partial-link" data-action="exception">Only some steps done?</button>`}</section>
    ${savedStrip(s)}
    <div class="quick-heading"><h3>Quick log</h3><span>Outside a routine</span></div><div class="refined-actions"><button data-action="quick-food">${icon('bowl')}<span>Food</span></button><button data-action="quick-litter">${icon('scoop')}<span>Litter</span></button><button data-action="quick-weight">${scaleIcon()}<span>Weight</span></button></div>
    ${!s.done?`<button class="health-reminder" data-action="checkin"><span class="health-dot"></span><span><strong>Kaddu’s daily check-in</strong><small>${s.checked?'Recorded today · tap to review':'Appetite, energy & stool'}</small></span>${icon('chevron')}</button>`:''}
    <div class="recent-heading"><h3>Last recorded</h3><button class="text-button" data-action="history">See all</button></div><button class="recent-care" data-action="${latest?'history-record':'litter'}" ${latest?'data-index="0"':''}><span class="mini-person">${latest?'Y':'P'}</span><span><strong>${latest?escapeHTML(latest.title):'Both litter boxes cleaned'}</strong><small>${latest?'Just now by you':'7:10 am by your partner'}</small></span>${icon('chevron')}</button>`;
}
function scaleIcon(){return '<svg viewBox="0 0 24 24" aria-hidden="true"><rect x="3" y="3" width="18" height="18" rx="5"/><path d="M7 8a7 7 0 0 1 10 0l-2 4H9ZM12 7v3"/></svg>'}
function displayWeight(s,name){const kg=s.weights?.[name]??(name==='Kaddu'?2.02:1.4);return (s.unit==='kg'?kg:kg*2.2046226218).toFixed(2)}
function refinedStepList(s){const steps=[['food','Wet food eaten'],['probiotic','Probiotic given'],['supplement','Immunity supplement given']].filter(([k])=>s.routine[k]);return steps.map(([key,label])=>{const remaining=['Kaddu','Imli'].filter(n=>!s.steps?.[n]?.[key]);return `<li>${label}${s.steps?`<small>${remaining.length?remaining.join(' & ')+' remaining':'Both recorded'}</small>`:''}</li>`}).join('')}
function refinedModal(s) {
  const type=s.modal.slice(6);
  let body='';
  if(type==='food')body=`<h2>Who ate?</h2><p>This records eating only. Supplements stay separate.</p><div class="who-ate">${['Kaddu','Imli'].map(n=>`<label><input type="checkbox" name="ate-${n}" checked><span class="avatar ${n.toLowerCase()}">${n[0]}</span><strong>${n}</strong></label>`).join('')}</div><label class="field">Meal<select name="food-type"><option>Wet food</option><option>Dry food</option><option>Treat</option></select></label>${primary('Save meal','save-quick-food')}`;
  if(type==='litter')body=`<h2>Litter, taken care of.</h2><p>Which boxes did you clean?</p>${['Box 1','Box 2'].map((n,i)=>`<label class="field box-option"><input type="checkbox" name="box-${i}" checked>${n}</label>`).join('')}${primary('Save cleaning','save-quick-litter')}<button class="text-button observation-link" data-action="stool-observation">Noticed something? Add an observation</button>`;
  if(type==='weight')body=`<h2>A little weigh-in.</h2><p>Add either or both. Units come from your profile.</p>${['Kaddu','Imli'].map(n=>`<label class="field">${n} (${s.unit})<input type="number" inputmode="decimal" name="weight-${n}" step="0.01" min="0.01" placeholder="${n==='Kaddu'?'2.02':'1.40'}"></label>`).join('')}${primary('Save weight','save-quick-weight')}`;
  return `<div class="modal-layer"><section class="sheet" role="dialog" aria-modal="true" aria-label="Log ${type}"><div class="sheet-grip"></div><div class="sheet-head"><span></span><button class="icon-btn" data-action="close" aria-label="Close dialog">${icon('close')}</button></div>${body}<div class="feedback" aria-live="polite"></div></section></div>`;
}
function refinedAction(s,action,root,button) {
  if(action.startsWith('quick-')){s.modal=action;render(s.id);requestAnimationFrame(()=>document.querySelector('[data-direction="refined"] .sheet button')?.focus());return true}
  const get=n=>root.querySelector(`[name="${n}"]`);
  if(action==='save-exception') {
    const keys=['food','probiotic','supplement'].filter(k=>s.routine[k]);
    const labels={food:'Ate wet food',probiotic:'Probiotic given',supplement:'Immunity supplement given'};
    const priorSteps=s.steps?structuredClone(s.steps):undefined;
    const next=structuredClone(s.steps||{Kaddu:{},Imli:{}});
    const items=[];
    for(const n of ['Kaddu','Imli']) {
      next[n] ||= {};
      const newly=keys.filter(k=>get(`exception-${n}-${k}`)?.checked&&!next[n][k]);
      for(const k of newly)next[n][k]=true;
      if(newly.length)items.push({title:n,detail:newly.map(k=>labels[k]).join(' · ')});
    }
    if(!items.length){root.querySelector('.feedback').textContent='Choose at least one new completed step.';return true}
    record(s,{title:'Care steps saved',kind:'routine',items,priorDone:s.done,priorSteps});
    s.steps=next;s.done=['Kaddu','Imli'].every(n=>keys.every(k=>next[n][k]));
    navigate(s,'today');return true;
  }
  if(action==='save-quick-food') {
    const names=['Kaddu','Imli'].filter(n=>get('ate-'+n).checked);
    if(!names.length){root.querySelector('.feedback').textContent='Choose at least one cat.';return true}
    const meal=get('food-type').value;
    record(s,{title:names.length===2?'Meal saved for both':`Meal saved for ${names[0]}`,kind:'meal',items:names.map(n=>({title:n,detail:`Ate ${meal.toLowerCase()} · just now · supplements not recorded`}))});
    navigate(s,'today');return true;
  }
  if(action==='save-quick-litter') {
    const boxes=[0,1].filter(i=>get('box-'+i).checked).map(i=>'Box '+(i+1));
    if(!boxes.length){root.querySelector('.feedback').textContent='Choose at least one box.';return true}
    record(s,{title:boxes.length===2?'Both litter boxes cleaned':boxes[0]+' cleaned',kind:'litter',items:[{title:boxes.join(' & '),detail:'Cleaned just now · no stool observation recorded'}]});navigate(s,'today');return true;
  }
  if(action==='save-quick-weight') {
    const entries=['Kaddu','Imli'].filter(n=>get('weight-'+n).value!=='').map(n=>[n,Number(get('weight-'+n).value)]);
    if(!entries.length||entries.some(([,v])=>!Number.isFinite(v)||v<=0)){root.querySelector('.feedback').textContent='Add at least one weight greater than zero.';return true}
    const priorWeights=s.weights?{...s.weights}:undefined;
    s.weights={...(s.weights||{}),...Object.fromEntries(entries.map(([n,v])=>[n,s.unit==='kg'?v:v/2.2046226218]))};
    record(s,{title:entries.length===2?'Weights saved':'Weight saved for '+entries[0][0],kind:'weight',priorWeights,items:entries.map(([n,v])=>({title:`${n}: ${v} ${s.unit}`,detail:'Measured today · just now by you'}))});navigate(s,'today');return true;
  }
  return false;
}
