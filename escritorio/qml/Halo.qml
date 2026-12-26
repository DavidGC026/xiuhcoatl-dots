import QtQuick

Canvas {
    id:light
    property color deep:"#e31334"
    property color gold:"#ffd881"
    onWidthChanged:requestPaint()
    onHeightChanged:requestPaint()
    onDeepChanged:requestPaint()
    onGoldChanged:requestPaint()
    onPaint:{
        let g=getContext("2d")
        let w=width,h=height
        if(w<=1||h<=1)return
        g.reset()
        const gradient=g.createRadialGradient(w/2,h*.46,0,w/2,h*.46,w*.48)
        gradient.addColorStop(0,Qt.alpha(light.deep,.32))
        gradient.addColorStop(.54,Qt.alpha(light.deep,.15))
        gradient.addColorStop(1,Qt.alpha(light.deep,0))
        g.fillStyle=gradient;g.fillRect(0,0,w,h)
        let seed=907
        function rnd(){seed=(16807*seed)%2147483647;return seed/2147483647}
        for(let i=0;i<114;++i){
            let a=rnd()*Math.PI*2,r=(.323+rnd()*.158)*w
            let x=w/2+Math.cos(a)*r,y=h*.462+Math.sin(a)*r*.88
            let d=w*.0038*(.2+rnd())
            g.fillStyle=Qt.alpha(i%3===0?light.deep:light.gold,.09+rnd()*.72)
            g.beginPath();g.arc(x,y,d/2,0,Math.PI*2);g.fill()
            if(i%11===0){
                g.fillStyle=Qt.alpha(light.gold,.42)
                g.fillRect(x-.22*d,y-2*d,.44*d,4*d)
                g.fillRect(x-1.5*d,y-.22*d,3*d,.44*d)
            }
        }
        g.save()
        g.translate(w/2,h*.881)
        g.scale(1,.118)
        const falloff=g.createRadialGradient(0,0,0,0,0,w*.45)
        falloff.addColorStop(0,Qt.alpha(light.gold,.35))
        falloff.addColorStop(.24,Qt.alpha(light.deep,.26))
        falloff.addColorStop(1,Qt.alpha(light.deep,0))
        g.fillStyle=falloff;g.fillRect(-w/2,-w/2,w,w)
        for(let j=1;j<4;j++) {
            g.lineWidth=w*(j===2?.0023:.0013)
            g.strokeStyle=Qt.alpha(j===2?light.gold:light.deep,j===2?.48:.58)
            g.beginPath();g.arc(0,0,w*(.18+j*.052),0,Math.PI*2);g.stroke()
        }
        g.restore()
    }
}
