FrontierGazette={}
local G=FrontierGazette
local Q=MySQL.query.await
local ready=false
local regions={
 {id='valentine',name='Valentine',x=-325,y=804},
 {id='rhodes',name='Rhodes',x=1330,y=-1293},
 {id='strawberry',name='Strawberry',x=-1790,y=-388},
 {id='blackwater',name='Blackwater',x=-785,y=-1322},
 {id='saintdenis',name='Saint Denis',x=2825,y=-1320},
 {id='vanhorn',name='Van Horn',x=3025,y=562},
 {id='annesburg',name='Annesburg',x=2948,y=1319},
 {id='armadillo',name='Armadillo',x=-3687,y=-2624},
 {id='tumbleweed',name='Tumbleweed',x=-5486,y=-2938},
 {id='wapiti',name='Wapiti',x=450,y=2216}
}
local known={global=true}
for _,r in ipairs(regions)do known[r.id]=true end
local categories={general=true,trade=true,imports=true,exports=true,medical=true,law=true,weather=true,town=true,industry=true,agriculture=true}
local function ensure()
 if ready then return end
 Q([[CREATE TABLE IF NOT EXISTS frontier_gazette (
 article_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 region VARCHAR(24) NOT NULL, category VARCHAR(24) NOT NULL,
 headline VARCHAR(160) NOT NULL, body TEXT NOT NULL,
 published BIGINT UNSIGNED NOT NULL, expires BIGINT UNSIGNED NOT NULL DEFAULT 0,
 KEY gazette_edition(region,published)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
 ready=true
end
local function validText(v,max)
 return type(v)=='string' and #v>0 and #v<=max*4 and utf8.len(v) and utf8.len(v)<=max and not v:find('[%z\1-\8\11\12\14-\31]')
end
-- Server-side export only. Stable keys prevent duplicate publication on event replay.
function G.publish(a)
 if type(a)~='table' or type(a.key)~='string' or #a.key>96 or not a.key:match('^[%w_:%-%.]+$') or not known[a.region] or not categories[a.category] or not validText(a.headline,160) or not validText(a.body,1800) then return false,'invalid_article' end
 local expires=a.expires or 0
 if type(expires)~='number' or expires~=expires or expires%1~=0 or expires<0 or expires>4102444800 then return false,'invalid_expiry' end
 local ok,err=pcall(function()
  ensure()
  Q('INSERT IGNORE INTO frontier_gazette(article_key,region,category,headline,body,published,expires) VALUES(?,?,?,?,?,?,?)',{a.key,a.region,a.category,a.headline,a.body,os.time(),expires})
 end)
 if not ok then print('[frontier_gazette] publish failed: '..tostring(err));return false,'database_unavailable' end
 return true
end
exports('PublishNews',G.publish)
function G.read(src)
 ensure()
 local out={regions={},localRegion='valentine',global={},localNews={},now=os.time()}
 local ped=GetPlayerPed(src);local pos=ped~=0 and GetEntityCoords(ped) or nil
 local best=math.huge
 for _,r in ipairs(regions)do
  out.regions[#out.regions+1]={id=r.id,name=r.name}
  if pos then local d=(pos.x-r.x)^2+(pos.y-r.y)^2;if d<best then best=d;out.localRegion=r.id end end
 end
 local query='SELECT category,headline,body,published,expires FROM frontier_gazette WHERE region=? ORDER BY published DESC,article_key DESC LIMIT 20'
 out.global=Q(query,{'global'})
 for _,r in ipairs(regions)do out.localNews[r.id]=Q(query,{r.id})end
 return out
end
MySQL.ready(function()
 local ok,err=pcall(ensure)
 if not ok then print('[frontier_gazette] '..tostring(err));return end
 G.publish({key='gazette:welcome:v1',region='global',category='general',headline='The Frontier Gazette opens its presses',body='Readers may now consult territorial dispatches and local editions from their character ledger. Trade notices, public affairs and reports from across the frontier will appear here as they become available.'})
end)
