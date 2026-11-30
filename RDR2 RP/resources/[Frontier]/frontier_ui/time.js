/* SQL DATETIME strings from Frontier trade are UTC, never local time. */
(function(root){
 'use strict';
 function format(value,locale='de-DE'){
  if(typeof value!=='string')return '—';
  const match=value.match(/^(\d{4}-\d{2}-\d{2})[ T](\d{2}:\d{2})(?::(\d{2}))?Z?$/);
  if(!match)return '—';
  const date=new Date(match[1]+'T'+match[2]+':'+(match[3]||'00')+'Z');
  if(!Number.isFinite(date.getTime()))return '—';
  return new Intl.DateTimeFormat(locale,{timeZone:'Europe/Berlin',year:'numeric',month:'2-digit',day:'2-digit',hour:'2-digit',minute:'2-digit',hourCycle:'h23',timeZoneName:'short'}).format(date);
 }
 root.FrontierTime={format};
})(typeof globalThis!=='undefined'?globalThis:this);
