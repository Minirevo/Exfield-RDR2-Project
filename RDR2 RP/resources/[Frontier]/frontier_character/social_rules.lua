-- Pure, server-owned card and wager rules. Chips have no monetary value.
FrontierSocialRules={}
local R=FrontierSocialRules
function R.deck(random)
 random=random or math.random
 local d={};for suit=1,4 do for rank=2,14 do d[#d+1]={rank=rank,suit=suit}end end
 for i=#d,2,-1 do local j=random(1,i);d[i],d[j]=d[j],d[i]end
 return d
end
function R.deal(deck,n)local h={};for i=1,n do h[i]=assert(table.remove(deck),'Deck exhausted')end;return h end
function R.blackjack(h)
 local sum,aces=0,0
 for _,c in ipairs(h)do if c.rank==14 then aces=aces+1;sum=sum+11 else sum=sum+math.min(10,c.rank)end end
 while sum>21 and aces>0 do aces=aces-1;sum=sum-10 end
 return sum
end
function R.poker(h)
 assert(#h==5)
 local counts,all={},{};local flush=true
 for _,c in ipairs(h)do counts[c.rank]=(counts[c.rank]or 0)+1;all[#all+1]=c.rank;flush=flush and c.suit==h[1].suit end
 table.sort(all,function(a,b)return a>b end)
 local straight=true;for i=2,5 do if all[i]~=all[i-1]-1 then straight=false end end
 local high=all[1]
 if all[1]==14 and all[2]==5 and all[3]==4 and all[4]==3 and all[5]==2 then straight=true;high=5 end
 local groups={};for rank,n in pairs(counts)do groups[#groups+1]={n=n,rank=rank}end
 table.sort(groups,function(a,b)return a.n==b.n and a.rank>b.rank or a.n>b.n end)
 local a,b=groups[1],groups[2]
 if straight and flush then return {8,high} end
 if a.n==4 then return {7,a.rank,b.rank}end
 if a.n==3 and b.n==2 then return {6,a.rank,b.rank}end
 if flush then return {5,table.unpack(all)}end
 if straight then return {4,high}end
 if a.n==3 then return {3,a.rank,b.rank,groups[3].rank}end
 if a.n==2 and b.n==2 then return {2,a.rank,b.rank,groups[3].rank}end
 if a.n==2 then return {1,a.rank,b.rank,groups[3].rank,groups[4].rank}end
 return {0,table.unpack(all)}
end
function R.compare(a,b)
 for i=1,math.max(#a,#b)do local x,y=a[i]or 0,b[i]or 0;if x~=y then return x>y and 1 or -1 end end
 return 0
end
function R.split(pot,winners)
 local result={};if #winners==0 then return result end
 table.sort(winners)
 local n=math.floor(pot/#winners);for i,id in ipairs(winners)do result[id]=n+(i<=pot%#winners and 1 or 0)end
 return result
end
function R.validDraw(indices)
 if type(indices)~='table' or #indices>3 then return false end
 local seen,n={},0;for k,i in pairs(indices)do
  if type(k)~='number' or k%1~=0 or k<1 or k>#indices or type(i)~='number' or i%1~=0 or i<1 or i>5 or seen[i] then return false end
  n=n+1;seen[i]=true
 end
 if n~=#indices then return false end
 return true
end
function R.validStake(n)return type(n)=='number' and n%1==0 and n>=1 and n<=25 end
