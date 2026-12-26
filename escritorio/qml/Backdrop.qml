import QtQuick

Canvas {
    id: bg
    property real cx: width*.17
    property real cy: height*.45
    property color deep: "#e31334"
    property color gold: "#ffd881"
    property bool compact: false
    onDeepChanged: requestPaint()
    onGoldChanged: requestPaint()
    onCxChanged: requestPaint()
    onCyChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        const g=getContext("2d")
        const w=width,h=height
        if(w<1 || h<1)return
        g.reset()
        const base=g.createLinearGradient(0,0,w,h)
        base.addColorStop(0,"#100b10");base.addColorStop(.45,"#0a090e");base.addColorStop(1,"#09080c")
        g.fillStyle=base;g.fillRect(0,0,w,h)
        function glow(x,y,r,color,opacity){
            const grad=g.createRadialGradient(x,y,0,x,y,r)
            grad.addColorStop(0,Qt.rgba(color.r,color.g,color.b,opacity))
            grad.addColorStop(.62,Qt.rgba(color.r,color.g,color.b,opacity*.29))
            grad.addColorStop(1,Qt.rgba(color.r,color.g,color.b,0))
            g.fillStyle=grad;g.fillRect(0,0,w,h)
        }
        const radius=Math.min(h*.64,w*.41)
        glow(cx,cy,radius,deep,compact?.078:.155)
        glow(w*.88,h*1.11,w*.44,deep,.058)
        glow(w*.69,-h*.12,w*.46,gold,.032)
        let seed=71230
        function rnd(){seed=(16807*seed)%2147483647;return seed/2147483647}
        const scale=Math.max(.7,h/980)
        const n=Math.round(w*h/1600)
        for(let j=0;j<n;++j) {
            const x=rnd()*w, y=rnd()*h
            const z=rnd()
            const a=(.045+z*z*z*.29)*(x>w*.32?.42:1)
            const size=(.43+z*.9)*scale
            g.fillStyle=Qt.rgba(1,.85+.14*rnd(),.74,a)
            g.fillRect(x,y,size,size)
            if(z>.991 && x<w*.32){
                g.fillStyle=Qt.rgba(1,.82,.55,.14)
                g.fillRect(x-size,y+.3*size,size*3,.4*size)
                g.fillRect(x+.3*size,y-size,.4*size,size*3)
            }
        }
        function threads(start,end,phase,opacity) {
            for(let j=0;j<23;j++){
                const i=j/22
                const ink=Qt.rgba(gold.r*(1-i)+deep.r*i,gold.g*(1-i)+deep.g*i,gold.b*(1-i)+deep.b*i,opacity*(.2+i*.8))
                g.beginPath()
                for(let k=0;k<=170;k++){
                    const t=k/170
                    const x=w*(start+t*(end-start))
                    const y=h*(phase + Math.sin(t*6.28+i*.4)*.042 + Math.sin(t*9.5+i*.9)*(.015+.035*i) + i*.018)
                    if(k===0)g.moveTo(x,y)
                    else g.lineTo(x,y)
                }
                const fade=g.createLinearGradient(start*w,0,end*w,0)
                fade.addColorStop(0,Qt.rgba(ink.r,ink.g,ink.b,start<=0?ink.a:0))
                fade.addColorStop(.38,ink)
                fade.addColorStop(1,Qt.rgba(ink.r,ink.g,ink.b,end>=1?ink.a:0))
                g.lineWidth=.68*scale;g.strokeStyle=fade;g.stroke()
            }
        }
        if(!compact)threads(-.07,.48,.515,.205)
        threads(.45,1.12,.965,.103)
    }
}
