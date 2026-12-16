import sys; sys.path.insert(0,'/home/claude/neos/tools')
import shot
def typ(sc,s,h=2):
    for ch in s: sc+=[f"K {ord(ch)} 0"]+["T"]*h
sc=[]
sc+=["K 255 0"]+["T"]*20
typ(sc,"calc")
sc+=["K 13 0"]+["T"]*30
typ(sc,"12*3.5=",1)
typ(sc,"+7=",1)
sc+=["T"]*40+["S"]
shot.run(sc,'/home/claude/neos/build/shots/calc')
