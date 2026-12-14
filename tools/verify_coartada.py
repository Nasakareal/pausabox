import json
from pathlib import Path

root = Path(__file__).resolve().parents[1]
cases = json.loads((root / 'lib/games/coartada/coartada_cases.dart').read_text().split("r'''", 1)[1].split("'''", 1)[0])
seats = {'silla', 'banco', 'sofá', 'sillón', 'cama'}

def validate(case):
    n, rooms = case['size'], case['rooms']
    furniture = dict(zip(case['objectCells'], case['objects']))
    rules = case['rules']
    legal = {p for p in range(n*n) if p not in furniture or furniture[p] in seats}
    def adjacent(p, q):
        return rooms[p] == rooms[q] and abs(p//n-q//n)+abs(p%n-q%n)==1
    def matches(p, rule):
        k,v = rule
        if k in ('room','aloneRoom'): return rooms[p]==v
        if k in ('seat','onlySeat'): return furniture.get(p)==v and v in seats
        if k=='floor': return p not in furniture
        if k=='wall': return sum(adjacent(p,q) for q in range(n*n))<4
        if k=='nearType': return any(t==v and adjacent(p,q) for q,t in furniture.items())
        raise AssertionError(k)
    def allows(i,q):
        return all(not (k=='aloneRoom' and rooms[q]==v or k=='onlySeat' and furniture.get(q)==v) for k,v in rules[i])
    domains = [{p for p in legal if all(matches(p,r) for r in rs)} for rs in rules]
    def candidates(i, placed):
        return [p for p in domains[i] if all(p//n!=q//n and p%n!=q%n and allows(i,q) and allows(j,p) for j,q in placed.items())]
    assert rules[0]==[] and len(furniture)==len(case['objectCells'])
    assert len(case['names'])==len(rules)==n and len(rooms)==n*n
    for obj in furniture.values():
        assert (root/'assets/games/coartada'/(obj.translate(str.maketrans('áéíóú','aeiou'))+'.png')).is_file(),obj
    results=[]
    def search(placed):
        if len(results)>1:return
        if len(placed)==n:
            if sum(rooms[q]==rooms[placed[0]] for q in placed.values())==2:
                results.append([placed[i] for i in range(n)])
            return
        opts={i:candidates(i,placed) for i in range(n) if i not in placed}
        i=min(opts,key=lambda i:len(opts[i]))
        for p in opts[i]:search({**placed,i:p})
    search({})
    assert results==[case['solution']],(case['title'],results)
    assert rooms[results[0][case['killer']]]==rooms[results[0][0]]
    assert any(furniture.get(p) in seats for p in results[0][1:])
    placed={}
    while len(placed)<n-1:
        opts={i:candidates(i,placed) for i in range(1,n) if i not in placed}
        forced=[i for i in opts if len(opts[i])==1]
        assert forced,(case['title'],opts)
        i=forced[0];placed[i]=opts[i][0]
    assert candidates(0,placed)==[case['solution'][0]]
    print(f"OK {n}x{n} | {case['title']}")

if __name__=='__main__':
    for case in cases:validate(case)
    print(f'{len(cases)} cases validated: unique solution and step-by-step deductions.')
