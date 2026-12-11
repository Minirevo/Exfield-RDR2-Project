local handlers,caller,current,applied={},'vorp_character',true,nil
Economy={Export=function()end,PositiveInteger=function(n,max)return type(n)=='number' and n%1==0 and n>0 and n<=max end,GetCharacterAccounts=function(s)assert(s==5);return true,{characterId='char',cash={id=17,balance_minor=1200}}end,Db=function()return true,'uuid' end,IsCurrentCharacter=function()return current end}
function exports(n,f)handlers[n]=f end
function GetInvokingResource()return caller end
dofile('server/transactions.lua')
Economy.Apply=function(actor,kind,from,to,amount,meta)applied={actor,kind,from,to,amount,meta};return true end
local pay=assert(handlers.AppearancePayment)
assert(pay(5,100,true) and not applied);assert(not pay(5,1300,true))
assert(not pay(5,0) and not pay(5,1.5) and not pay(5,-1))
caller='frontier_jobs';assert(not pay(5,100))
caller='vorp_barbershop';current=false;assert(not pay(5,100))
current=true;assert(pay(5,100));assert(applied[1]=='resource:vorp_barbershop' and applied[2]=='debit' and applied[3]==17 and applied[4]==0 and applied[5]==100)
print('Appearance payment resource boundary and cash debit passed')
