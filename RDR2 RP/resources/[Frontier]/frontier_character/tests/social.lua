dofile('social_rules.lua')
local R=FrontierSocialRules
local function hand(r,s)local out={};for i,v in ipairs(r)do out[i]={rank=v,suit=type(s)=='table'and s[i]or s or ((i-1)%4+1)}end;return out end
local d=R.deck();assert(#d==52);local used={};for _,c in ipairs(d)do local k=c.rank..':'..c.suit;assert(not used[k]);used[k]=true end
assert(R.blackjack(hand({14,14,9}))==21)
assert(R.blackjack(hand({14,13,5}))==16)
assert(R.poker(hand({14,13,12,11,10},1))[1]==8)
assert(R.poker(hand({14,5,4,3,2}))[2]==5)
assert(R.poker(hand({2,2,2,3,3}))[1]==6)
assert(R.poker(hand({10,10,9,9,4}))[1]==2)
assert(R.compare(R.poker(hand({14,14,5,6,8})),R.poker(hand({13,13,14,6,8})))==1)
assert(R.compare({1,14,13},{1,14,13})==0)
local p=R.split(11,{'b','a','c'});assert(p.a+p.b+p.c==11 and p.a==4)
assert(R.validDraw({1,3,5}) and R.validDraw({}) and not R.validDraw({1,1}) and not R.validDraw({1,2,3,4}))
assert(R.validStake(25)and not R.validStake(26)and not R.validStake(0)and not R.validStake(1.5))
print('Social deck, blackjack, poker ranking, chip splits and action validation passed')
