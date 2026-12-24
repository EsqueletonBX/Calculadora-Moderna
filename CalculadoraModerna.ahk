;@Ahk2Exe-SetDescription Calculadora Moderna
;@Ahk2Exe-SetProductName Calculadora Moderna
;@Ahk2Exe-SetCompanyName EsqueletonBX
;@Ahk2Exe-SetCopyright © 2026 EsqueletonBX
;@Ahk2Exe-SetFileVersion 2.4.0
;@Ahk2Exe-SetProductVersion 2.4.0
;@Ahk2Exe-SetOrigFilename CalculadoraModerna.exe

#Requires AutoHotkey v2.0
#SingleInstance Force
#DllLoad gdiplus
#DllLoad dwmapi
#DllLoad msvcrt
; ══════════════════════════════════════════════════════════════════════
;  CALCULADORA FLUENT  ·  AutoHotkey v2.0.35
;  Un solo archivo, sin librerías externas. Interfaz dibujada con GDI+.
;  Temas: Mica · Mica Alt · Acrílico · Sólido · HyperGlass
;
;  Índice:  Motor (cálculo) · Prog (programador) · Gfx (dibujo) ·
;           Tema (colores y materiales) · Ed (campos de texto) ·
;           Unidades · Calculos (herramientas) · App (ventana y vistas)
; ══════════════════════════════════════════════════════════════════════
KeyHistory(0)
ListLines(0)
App.Start()
Critical("Off")

; ══════════════════════════ MOTOR DE CÁLCULO ══════════════════════════
class Motor {
    static ang := "DEG"          ; DEG, RAD o GRA
    static coma := true          ; true: 1.234,5   false: 1,234.5
    static miles := true
    static dec := "Auto"
    static ans := 0, ansAbs := 0
    static ansTxt := ""          ; texto del último resultado (para no perder precisión)
    static PI := 3.141592653589793, E := 2.718281828459045
    static fns := Map("sen", "sen", "sin", "sen", "cos", "cos", "tan", "tan", "tg", "tan"
        , "asen", "asen", "asin", "asen", "arcsen", "asen", "acos", "acos", "arccos", "acos", "atan", "atan", "arctan", "atan"
        , "senh", "senh", "sinh", "senh", "cosh", "cosh", "tanh", "tanh"
        , "asenh", "asenh", "asinh", "asenh", "acosh", "acosh", "atanh", "atanh"
        , "ln", "ln", "log", "log", "log2", "log2", "logb", "logb", "exp", "exp"
        , "√", "raiz", "raiz", "raiz", "raíz", "raiz", "sqrt", "raiz", "∛", "cbrt", "cbrt", "cbrt", "raizn", "raizn"
        , "abs", "abs", "signo", "signo", "piso", "piso", "floor", "piso", "techo", "techo", "ceil", "techo"
        , "redondear", "red", "round", "red", "frac", "frac", "mcd", "mcd", "gcd", "mcd", "mcm", "mcm", "lcm", "mcm"
        , "min", "min", "max", "max", "prom", "prom", "suma", "suma", "gamma", "gamma", "azar", "azar", "rand", "azar"
        , "grados", "grados", "radianes", "radianes")
    static reId := ""

    static Init() {
        nombres := []
        for k in this.fns
            nombres.Push(k)
        for k in ["ans", "nCr", "nPr", "mod", "pi", "phi", "π", "φ", "τ", "e", "x"]
            nombres.Push(k)
        ; de más largo a más corto, para reconocer "senh" antes que "sen"
        loop nombres.Length - 1 {
            i := A_Index
            loop nombres.Length - i
                if StrLen(nombres[A_Index]) < StrLen(nombres[A_Index + 1])
                    t := nombres[A_Index], nombres[A_Index] := nombres[A_Index + 1], nombres[A_Index + 1] := t
        }
        s := ""
        for k in nombres
            s .= (s = "" ? "" : "|") k
        this.reId := "iA)(?:" s ")"
    }

    static Falla(msj) {
        throw Error(msj, -1, "calc")
    }

    ; ── Análisis ───────────────────────────────────────────────────────
    static Tokens(s) {
        s := StrReplace(StrReplace(StrReplace(StrReplace(s, "−", "-"), "·", "×"), "*", "×"), "/", "÷")
        r := [], p := 1, n := StrLen(s)
        while p <= n {
            c := SubStr(s, p, 1)
            if (c = " " || c = "`t" || c = "`n" || c = "`r") {
                p++
                continue
            }
            if RegExMatch(s, "A)(?:\d[\d.,]*|[.,]\d+)(?:E[+-]?\d+|e[+-]?\d+)?", &m, p) {
                r.Push({t: "num", v: this.Num(m[0])})
                p += m.Len
                continue
            }
            if InStr("+-×÷^()!%;²³", c) {
                r.Push({t: c, v: c})
                p++
                continue
            }
            if (SubStr(s, p, 2) = "⁻¹") {
                r.Push({t: "inv", v: ""})
                p += 2
                continue
            }
            if RegExMatch(s, this.reId, &m, p) {
                id := StrLower(m[0]), p += m.Len
                if this.fns.Has(id)
                    r.Push({t: "fn", v: this.fns[id]})
                else if (id = "ncr" || id = "npr" || id = "mod")
                    r.Push({t: id, v: id})
                else if (id = "x")
                    r.Push({t: "x", v: ""})
                else
                    r.Push({t: "num2", v: id = "ans" ? this.ans : id = "e" ? this.E
                        : (id = "phi" || id = "φ") ? 1.618033988749895 : id = "τ" ? 2 * this.PI : this.PI})
                continue
            }
            this.Falla("No reconozco «" c "»")
        }
        return r
    }

    static Num(t) {
        if (this.ansTxt != "" && t == this.ansTxt)
            return this.ansAbs
        ex := ""
        if RegExMatch(t, "i)e[+-]?\d+$", &m)
            ex := m[0], t := SubStr(t, 1, StrLen(t) - m.Len)
        StrReplace(t, ",", ",", , &nc), StrReplace(t, ".", ".", , &np)
        if (nc && np) {                                    ; 1.234,56  o  1,234.56
            if InStr(t, ",", , -1) > InStr(t, ".", , -1)
                t := StrReplace(StrReplace(t, "."), ",", ".")
            else
                t := StrReplace(t, ",")
        } else if (nc > 1 || np > 1 || RegExMatch(t, "^[1-9]\d{0,2}" (this.coma ? "\." : ",") "\d{3}$")) {   ; 1.234.567
            if !RegExMatch(t, "^\d{1,3}([.,]\d{3})+$")
                this.Falla("Número mal escrito")
            t := StrReplace(StrReplace(t, "."), ",")
        } else
            t := StrReplace(t, ",", ".")
        if (ex = "" && !InStr(t, ".") && StrLen(t) <= 18)
            return Integer(t)
        if (SubStr(t, 1, 1) = ".")
            t := "0" t
        if (SubStr(t, -1) = ".")
            t .= "0"
        return Float((InStr(t, ".") || ex = "" ? t : t ".0") ex)
    }

    static Parse(s) {
        o := {tk: this.Tokens(s), p: 1}
        if !o.tk.Length
            this.Falla("Expresión vacía")
        n := this.PSuma(o)
        if (o.p <= o.tk.Length)
            this.Falla(o.tk[o.p].t = ")" ? "Sobra un paréntesis" : "Expresión incompleta")
        return n
    }
    static Pk(o) => o.p <= o.tk.Length ? o.tk[o.p].t : ""

    static PSuma(o) {
        a := this.PProd(o)
        while (this.Pk(o) = "+" || this.Pk(o) = "-") {
            k := o.tk[o.p++].t, b := this.PProd(o)
            a := {k: k, a: a, b: b}
        }
        return a
    }
    static PProd(o) {
        a := this.PComb(o)
        loop {
            k := this.Pk(o)
            if (k = "×" || k = "÷" || k = "mod")
                o.p++
            else if (k = "num2" || k = "x" || k = "fn" || k = "(" || (k = "num" && o.tk[o.p - 1].t != "num"))
                k := "×"                                  ; multiplicación implícita: 2π, 3(4+1)
            else
                return a
            a := {k: k, a: a, b: this.PComb(o)}
        }
    }
    static PComb(o) {
        a := this.PUn(o)
        while (this.Pk(o) = "ncr" || this.Pk(o) = "npr")
            k := o.tk[o.p++].t, a := {k: k, a: a, b: this.PUn(o)}
        return a
    }
    static PUn(o) {
        k := this.Pk(o)
        if (k = "-") {
            o.p++
            return {k: "neg", a: this.PUn(o)}
        }
        if (k = "+") {
            o.p++
            return this.PUn(o)
        }
        return this.PPot(o)
    }
    static PPot(o) {
        a := this.PPost(o)
        if (this.Pk(o) = "^") {
            o.p++
            return {k: "^", a: a, b: this.PUn(o)}
        }
        return a
    }
    static PPost(o) {
        a := this.PPrim(o)
        loop {
            switch k := this.Pk(o) {
                case "!": a := {k: "!", a: a}
                case "%": a := {k: "%", a: a}
                case "²": a := {k: "^", a: a, b: {k: "num", v: 2}}
                case "³": a := {k: "^", a: a, b: {k: "num", v: 3}}
                case "inv": a := {k: "÷", a: {k: "num", v: 1}, b: a}
                default: return a
            }
            o.p++
        }
    }
    static PPrim(o) {
        k := this.Pk(o)
        if (k = "")
            this.Falla("Expresión incompleta")
        t := o.tk[o.p++]
        switch k {
            case "num", "num2": return {k: "num", v: t.v}
            case "x": return {k: "x"}
            case "(":
                a := this.PSuma(o)
                this.Cierra(o)
                return a
            case "fn":
                f := t.v, args := []
                if (this.Pk(o) = "(") {
                    o.p++
                    if (this.Pk(o) != ")" && !(f = "azar" && this.Pk(o) = ""))
                        loop {
                            args.Push(this.PSuma(o))
                            if (this.Pk(o) != ";")
                                break
                            o.p++
                        }
                    this.Cierra(o)
                } else if (f != "azar")
                    args.Push(f = "raiz" || f = "cbrt" ? this.PPrim(o) : this.PPot(o))
                mn := 1, mx := 1
                switch f {
                    case "logb", "raizn": mn := 2, mx := 2
                    case "red": mx := 2
                    case "azar": mn := 0, mx := 2
                    case "mcd", "mcm", "min", "max", "prom", "suma": mx := 999
                }
                if (args.Length < mn || args.Length > mx)
                    this.Falla(mn = 2 ? "Faltan datos: usá a;b" : "Cantidad de datos incorrecta")
                return {k: "fn", f: f, r: args}
        }
        this.Falla("Expresión incompleta")
    }
    static Cierra(o) {
        k := this.Pk(o)
        if (k = ")")
            o.p++
        else if (k != "")                                  ; los paréntesis finales se cierran solos
            this.Falla("Falta cerrar un paréntesis")
    }

    ; ── Evaluación ─────────────────────────────────────────────────────
    static Calc(s) => this.Fin(this.Ev(this.Parse(s)))
    static Fin(v) {
        if (v is Float) && (v != v || Abs(v) > 1.7976931348623157e308)
            this.Falla("Número demasiado grande")
        return v
    }

    static Ev(n, x := unset) {
        switch n.k {
            case "num": return n.v
            case "x":
                if !IsSet(x)
                    this.Falla("La x se usa en Gráficas y Ecuaciones")
                return x
            case "+", "-":
                a := this.Ev(n.a, x?)
                if (n.b.k = "%")                           ; 200 + 10% = 220
                    b := this.Div(this.Mul(a, this.Ev(n.b.a, x?)), 100)
                else
                    b := this.Ev(n.b, x?)
                return this.Sum(a, n.k = "+" ? b : -b)
            case "×": return this.Mul(this.Ev(n.a, x?), this.Ev(n.b, x?))
            case "÷": return this.Div(this.Ev(n.a, x?), this.Ev(n.b, x?))
            case "^": return this.Pot(this.Ev(n.a, x?), this.Ev(n.b, x?))
            case "neg": return -this.Ev(n.a, x?)
            case "%": return this.Div(this.Ev(n.a, x?), 100)
            case "!": return this.Fact(this.Ev(n.a, x?))
            case "mod":
                a := this.Ev(n.a, x?), b := this.Ev(n.b, x?)
                if (b = 0)
                    this.Falla("No se puede dividir por cero")
                return Mod(a, b)
            case "ncr", "npr":
                a := this.Ent(this.Ev(n.a, x?)), b := this.Ent(this.Ev(n.b, x?))
                if (a < 0 || b < 0 || b > a)
                    this.Falla("Se necesita n ≥ r ≥ 0")
                r := 1
                if (n.k = "ncr" && b > a - b)
                    b := a - b
                if (b > 100000)
                    this.Falla("Número demasiado grande")
                loop b {
                    r := this.Mul(r, a - b + A_Index)
                    if (n.k = "ncr")
                        r := this.Div(r, A_Index)
                }
                return r
            case "fn":
                r := []
                for q in n.r
                    r.Push(this.Ev(q, x?))
                return this.Fn(n.f, r)
        }
    }

    static Sum(a, b) {
        r := Float(a) + b
        if (a is Integer) && (b is Integer) && Abs(r) < 9.2e18
            return a + b
        if (r != 0 && Abs(r) < 1e-15 * Max(Abs(a), Abs(b)))    ; ruido binario: 0,3 - 0,1×3 = 0
            return 0
        return r
    }
    static Mul(a, b) {
        r := Float(a) * b
        return (a is Integer) && (b is Integer) && Abs(r) < 9.2e18 ? a * b : r
    }
    static Div(a, b) {
        if (b = 0)
            this.Falla("No se puede dividir por cero")
        if (a is Integer) && (b is Integer) && Mod(a, b) = 0
            return a // b
        return a / b
    }
    static Pot(a, b) {
        if (a = 0) {
            if (b < 0)
                this.Falla("No se puede dividir por cero")
            return b = 0 ? 1 : 0
        }
        ent := b = Floor(b)
        if (a < 0 && !ent)
            this.Falla("Raíz de un número negativo")
        r := Exp(b * Ln(Abs(a)))
        if (r > 1.7e308)
            this.Falla("Número demasiado grande")
        if (a is Integer) && ent && b >= 0 && r < 9e18
            return a ** Integer(b)
        r := DllCall("msvcrt\pow", "double", Abs(a), "double", b, "cdecl double")
        return a < 0 && Mod(Floor(b), 2) != 0 ? -r : r
    }
    static Ent(v) {
        if (v != Floor(v) || Abs(v) > 9e18)
            this.Falla("Se necesita un número entero")
        return Integer(v)
    }
    static Fact(v) {
        if (v = Floor(v)) {
            if (v < 0)
                this.Falla("Factorial de un número negativo")
            if (v > 170)
                this.Falla("Número demasiado grande")
            r := 1
            loop Integer(v)
                r := this.Mul(r, A_Index)
            return r
        }
        return this.Gamma(v + 1)
    }
    static Gamma(z) {
        if (z = Floor(z)) {
            if (z <= 0)
                this.Falla("Gamma no está definida ahí")
            return this.Fact(z - 1)
        }
        try {
            v := DllCall("ucrtbase\tgamma", "double", z, "cdecl double")
            if (v = v && Abs(v) < 1.7e308)
                return v
        }
        if (z < 0.5)
            return this.PI / (Sin(this.PI * z) * this.Gamma(1 - z))
        if (z > 171.6)
            this.Falla("Número demasiado grande")
        z -= 1, s := 0.99999999999980993
        for c in [676.5203681218851, -1259.1392167224028, 771.32342877765313, -176.61502916214059
                , 12.507343278686905, -0.13857109526572012, 9.9843695780195716e-6, 1.5056327351493116e-7]
            s += c / (z + A_Index)
        t := z + 7.5
        return Sqrt(2 * this.PI) * t ** (z + 0.5) * Exp(-t) * s
    }
    static ARad(v) => this.ang = "DEG" ? v * this.PI / 180 : this.ang = "GRA" ? v * this.PI / 200 : v
    static DeRad(v) => this.ang = "DEG" ? v * 180 / this.PI : this.ang = "GRA" ? v * 200 / this.PI : v
    static Lim(v) => Abs(v) < 1e-15 ? 0 : v
    static Trig(f, v) {
        if (this.ang != "RAD")
            v := Mod(v, this.ang = "DEG" ? 360 : 400)
        r := this.ARad(v), s := Sin(r), c := Cos(r)
        if (this.ang != "RAD")
            s := this.Lim(s), c := this.Lim(c)
        if (f = "sen")
            return s
        if (f = "cos")
            return c
        if (Abs(c) < 1e-15)
            this.Falla("La tangente no está definida ahí")
        return this.ang != "RAD" && Abs(Abs(s) - Abs(c)) < 1e-15 ? (s * c > 0 ? 1 : -1) : s / c
    }
    static C1(f, v) => DllCall("msvcrt\" f, "double", v, "cdecl double")
    static Mcd(a, b) {
        a := Abs(this.Ent(a)), b := Abs(this.Ent(b))
        while b
            t := Mod(a, b), a := b, b := t
        return a
    }
    static LnP(v) {
        if (v <= 0)
            this.Falla("Logaritmo de un número no positivo")
        return Ln(v)
    }
    static Fn(f, r) {
        a := r.Length ? r[1] : 0
        switch f {
            case "sen", "cos", "tan": return this.Trig(f, a)
            case "asen", "acos":
                if (Abs(a) > 1)
                    this.Falla("El valor debe estar entre -1 y 1")
                return this.DeRad(f = "asen" ? ASin(a) : ACos(a))
            case "atan": return this.DeRad(ATan(a))
            case "senh": return this.C1("sinh", a)
            case "cosh": return this.C1("cosh", a)
            case "tanh": return this.C1("tanh", a)
            case "asenh": return a < 0 ? -Ln(-a + Sqrt(a * a + 1)) : Ln(a + Sqrt(a * a + 1))
            case "acosh":
                if (a < 1)
                    this.Falla("El valor debe ser 1 o mayor")
                return Ln(a + Sqrt(a * a - 1))
            case "atanh":
                if (Abs(a) >= 1)
                    this.Falla("El valor debe estar entre -1 y 1")
                return Ln((1 + a) / (1 - a)) / 2
            case "ln": return this.LnP(a)
            case "log":
                this.LnP(a)
                return Log(a)
            case "log2", "logb":
                b := f = "log2" ? 2 : r[2]
                if (b <= 0 || b = 1)
                    this.Falla("Base de logaritmo no válida")
                v := this.LnP(a) / Ln(b)
                return Abs(v - Round(v)) < 1e-13 ? Round(v) : v
            case "exp": return Exp(a)
            case "raiz":
                if (a < 0)
                    this.Falla("Raíz de un número negativo")
                v := Sqrt(a)
                return (a is Integer) && v = Floor(v) && v < 3e9 && Integer(v) * Integer(v) = a ? Integer(v) : v
            case "cbrt": return this.RaizN(3, a)
            case "raizn": return this.RaizN(a, r[2])
            case "abs": return Abs(a)
            case "signo": return a > 0 ? 1 : a < 0 ? -1 : 0
            case "piso": return Abs(a) < 9e18 ? Floor(a) : a
            case "techo": return Abs(a) < 9e18 ? Ceil(a) : a
            case "red": return Round(a, r.Length > 1 ? this.Ent(r[2]) : 0) + 0
            case "frac": return Abs(a) < 9e18 ? a - Integer(a) : 0
            case "mcd", "mcm":
                v := Abs(this.Ent(a))
                loop r.Length - 1 {
                    b := r[A_Index + 1], g := this.Mcd(v, b)
                    v := f = "mcd" ? g : g ? this.Mul(v // g, Abs(this.Ent(b))) : 0
                }
                return v
            case "min": return Min(r*)
            case "max": return Max(r*)
            case "prom", "suma":
                v := 0
                for q in r
                    v := this.Sum(v, q)
                return f = "suma" ? v : this.Div(v, r.Length)
            case "gamma": return this.Gamma(a)
            case "azar":
                if (r.Length = 0)
                    return Random()
                return r.Length = 1 ? Random(1, this.Ent(a)) : Random(this.Ent(a), this.Ent(r[2]))
            case "grados": return a * 180 / this.PI
            case "radianes": return a * this.PI / 180
        }
    }
    static RaizN(n, a) {
        if (n = 0)
            this.Falla("Índice de raíz no válido")
        impar := n = Floor(n) && Mod(Integer(n), 2) != 0
        if (a < 0 && !impar)
            this.Falla("Raíz de un número negativo")
        if (a = 0)
            return 0
        v := this.C1b(Abs(a), 1 / n), q := Round(v)
        if (Abs(v - q) < 1e-9 && Abs(q) < 1e6 && n > 0 && n < 60 && q ** n = Abs(a))
            v := q
        return a < 0 ? -v : v
    }
    static C1b(a, b) => DllCall("msvcrt\pow", "double", a, "double", b, "cdecl double")

    ; ── Formato ────────────────────────────────────────────────────────
    static Fmt(v, grupo := true, dec := "") {
        if !(v is Number)
            return v
        if (dec = "")
            dec := this.dec
        ex := ""
        if (v is Integer)
            s := String(v)
        else {
            s := Format("{:.15g}", v)
            if RegExMatch(s, "e([+-])0*(\d+)$", &m) {
                if (m[1] = "-" && m[2] <= 7)
                    s := RTrim(Format("{:.20f}", Float(s)), "0"), s := this.Recorta(s)
                else
                    ex := "E" (m[1] = "-" ? "-" : "") m[2], s := SubStr(s, 1, m.Pos - 1)
            }
            if (s = "-0")
                s := "0"
        }
        if (dec != "Auto" && ex = "" && InStr(s, "."))
            s := Format("{:." dec "f}", Round(Float(s), dec))
        return this.Sep(s, grupo) ex
    }
    ; deja 15 cifras significativas en números chicos (0,00001234)
    static Recorta(s) {
        if RegExMatch(s, "^(-?0\.0*)(\d{15})(\d)\d*$", &m)
            return RTrim(m[1] (m[2] + (m[3] >= 5)), "0")
        return s
    }
    static Sep(s, grupo) {
        p := InStr(s, "."), i := p ? SubStr(s, 1, p - 1) : s, d := p ? SubStr(s, p + 1) : ""
        if (grupo && this.miles)
            i := RegExReplace(i, "(?<=\d)(?=(?:\d{3})+$)", this.coma ? "." : ",")
        return i (p ? (this.coma ? "," : ".") d : "")
    }
    ; valor de un campo de las herramientas (acepta expresiones)
    static Val(t, nom := "") {
        if (Trim(t) = "")
            this.Falla(nom = "" ? "Completá los campos" : "Falta completar «" nom "»")
        return this.Calc(t)
    }
    static Lista(t) {
        r := []
        t := RegExReplace(Trim(t, " `t`r`n;"), "[\s;]+", ";")
        loop parse t, ";" {
            StrReplace(A_LoopField, ",", ",", , &nc)
            if (nc > 1 && !InStr(A_LoopField, ".")) {
                loop parse A_LoopField, ","
                    r.Push(this.Calc(A_LoopField))
            } else if (A_LoopField != "")
                r.Push(this.Calc(A_LoopField))
        }
        if !r.Length
            this.Falla("Escribí una lista de números separados por espacio o `;")
        return r
    }
}

; ══════════════════════════ MODO PROGRAMADOR ══════════════════════════
class Prog {
    static bits := 64, sis := 10
    static Ajusta(v) {
        if (this.bits = 64)
            return v
        m := (1 << this.bits) - 1, v &= m
        return v >> (this.bits - 1) & 1 ? v - m - 1 : v
    }
    static Txt(v, b) {
        if (b = 10)
            return String(v)
        if (this.bits < 64)
            v &= (1 << this.bits) - 1
        if (b = 16)
            return Format("{:X}", v)
        if (b = 8)
            return Format("{:o}", v)
        s := ""
        loop {
            s := (v & 1) s, v := v >>> 1
        } until v = 0
        return s
    }
    static Bonito(v, b) {
        s := this.Txt(v, b)
        if (b = 10)
            return Motor.Sep(s, true)
        return RegExReplace(s, "(?<=\w)(?=(?:\w{" (b = 8 ? 3 : 4) "})+$)", " ")
    }
    static Num(t) {
        if (this.sis = 10 && this.bits = 64 && t = "9223372036854775808")
            return 1 << 63
        v := 0, lim := this.bits = 64 ? 0 : (1 << this.bits) - 1
        loop parse t {
            d := InStr("0123456789ABCDEF", A_LoopField) - 1
            if (d < 0 || d >= this.sis)
                Motor.Falla("Dígito «" A_LoopField "» no válido en base " this.sis)
            if (this.sis = 10 && v > (0x7FFFFFFFFFFFFFFF - d) // 10)
                Motor.Falla("No entra en 64 bits")
            if (this.sis != 10 && (v >>> (64 - (this.sis = 16 ? 4 : this.sis = 8 ? 3 : 1))) != 0)
                Motor.Falla("No entra en 64 bits")
            v := v * this.sis + d
        }
        if (lim && v > lim)
            Motor.Falla("No entra en " this.bits " bits")
        return this.Ajusta(v)
    }
    static Calc(s) {
        s := StrUpper(StrReplace(StrReplace(StrReplace(s, "×", "*"), "÷", "/"), "−", "-"))
        o := {tk: [], p: 1}, p := 1
        while p <= StrLen(s) {
            if RegExMatch(s, "A)\s+", &m, p) {
                p += m.Len
                continue
            }
            if !RegExMatch(s, "A)(?:NAND|NOR|NOT|AND|XOR|OR|MOD|ROL|ROR|ANS|<<|>>|[-+*/()]|[0-9A-F]+)", &m, p)
                Motor.Falla("No reconozco «" SubStr(s, p, 1) "»")
            o.tk.Push(m[0]), p += m.Len
        }
        if !o.tk.Length
            Motor.Falla("Expresión vacía")
        v := this.Niv(o, 1)
        if (o.p <= o.tk.Length)
            Motor.Falla("Expresión incompleta")
        return v
    }
    static niveles := [["OR", "NOR"], ["XOR"], ["AND", "NAND"], ["<<", ">>", "ROL", "ROR"], ["+", "-"], ["*", "/", "MOD"]]
    static Pk(o) => o.p <= o.tk.Length ? o.tk[o.p] : ""
    static Niv(o, n) {
        if (n > 6)
            return this.Un(o)
        a := this.Niv(o, n + 1)
        loop {
            k := this.Pk(o), ok := false
            for q in this.niveles[n]
                if (q = k)
                    ok := true
            if !ok
                return a
            o.p++
            a := this.Ajusta(this.Op(k, a, this.Niv(o, n + 1)))
        }
    }
    static Op(k, a, b) {
        nb := this.bits, m := nb = 64 ? -1 : (1 << nb) - 1
        switch k {
            case "OR": return a | b
            case "NOR": return ~(a | b)
            case "XOR": return a ^ b
            case "AND": return a & b
            case "NAND": return ~(a & b)
            case "+": return a + b
            case "-": return a - b
            case "*": return a * b
            case "/", "MOD":
                if (b = 0)
                    Motor.Falla("No se puede dividir por cero")
                if (b = -1)
                    return k = "/" ? -a : 0
                return k = "/" ? a // b : Mod(a, b)
            case "<<", ">>":
                if (b < 0)
                    Motor.Falla("Desplazamiento negativo")
                if (b >= nb)
                    return k = "<<" ? 0 : a < 0 ? -1 : 0
                return k = "<<" ? a << b : a >> b
            case "ROL", "ROR":
                b := Mod(Mod(b, nb) + nb, nb)
                if (b = 0)
                    return a
                a &= m
                if (k = "ROR")
                    b := nb - b
                return ((a << b) | (a >>> (nb - b))) & m
        }
    }
    static Un(o) {
        k := this.Pk(o)
        if (k = "")
            Motor.Falla("Expresión incompleta")
        o.p++
        switch k {
            case "-": return this.Ajusta(-this.Un(o))
            case "+": return this.Un(o)
            case "NOT": return this.Ajusta(~this.Un(o))
            case "ANS": return this.Ajusta(App.progVal)
            case "(":
                v := this.Niv(o, 1)
                if (this.Pk(o) = ")")
                    o.p++
                else if (this.Pk(o) != "")
                    Motor.Falla("Falta cerrar un paréntesis")
                return v
        }
        if !RegExMatch(k, "^[0-9A-F]+$")
            Motor.Falla("Expresión incompleta")
        return this.Num(k)
    }
}

; ══════════════════════════ DIBUJO (GDI+) ═════════════════════════════
class Gfx {
    static hdc := 0, hbm := 0, viejo := 0, bmp := 0, g := 0, esc := 1
    static pinceles := Map(), lapices := Map(), fuentes := Map(), formatos := Map()
    static fam := Map(), iconos := Map(), letra := "Nítido"
    static x1 := -1e9, y1 := -1e9, x2 := 1e9, y2 := 1e9     ; zona que se está redibujando
    static Fuera(x, y, w, h) => x > this.x2 || y > this.y2 || x + w < this.x1 || y + h < this.y1
    static Zona(z := 0) {
        this.x1 := z ? z[1] : -1e9, this.y1 := z ? z[2] : -1e9, this.x2 := z ? z[1] + z[3] : 1e9, this.y2 := z ? z[2] + z[4] : 1e9
    }

    static Init() {
        si := Buffer(24, 0), NumPut("uint", 1, si)
        DllCall("gdiplus\GdiplusStartup", "ptr*", &t := 0, "ptr", si, "ptr", 0)
        this.fam["n"] := this.Familia(["Segoe UI", "Tahoma", "Arial"], &h)
        this.fam["s"] := this.Familia(["Segoe UI Semibold"], &h)
        this.fam["l"] := this.Familia(["Segoe UI", "Tahoma", "Arial"], &h2)
        this.fam["m"] := this.Familia(["Cascadia Mono", "Consolas", "DejaVu Sans Mono", "Courier New"], &h2)
        this.negrita := !this.fam["s"]
        if this.negrita
            this.fam["s"] := this.fam["n"]
        SetTimer(ObjBindMethod(this, "Recorta"), -6000)    ; ya arrancó: lo que usó para abrirse se lo devuelve a Windows
    }
    ; Devuelve a Windows la memoria que el programa ya no está usando (la de arrancar, la de una pantalla que
    ; se cerró). No pierde nada: si vuelve a necesitar algo, Windows se lo da al instante
    static Recorta(*) => DllCall("psapi\EmptyWorkingSet", "ptr", -1)
    static Familia(lista, &hay) {
        for n in lista
            if !DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", n, "ptr", 0, "ptr*", &f := 0) && f {
                hay := true
                return f
            }
        hay := false
        if (lista.Length > 2)
            DllCall("gdiplus\GdipGetGenericFontFamilySansSerif", "ptr*", &f := 0)
        return lista.Length > 2 ? f : 0
    }
    static Lienzo(pw, ph) {
        if this.g {
            DllCall("gdiplus\GdipDeleteGraphics", "ptr", this.g), DllCall("gdiplus\GdipDisposeImage", "ptr", this.bmp)
            DllCall("SelectObject", "ptr", this.hdc, "ptr", this.viejo), DllCall("DeleteObject", "ptr", this.hbm)
            DllCall("DeleteDC", "ptr", this.hdc)
        }
        bi := Buffer(40, 0)
        NumPut("uint", 40, "int", pw, "int", -ph, "ushort", 1, "ushort", 32, bi)
        this.hdc := DllCall("CreateCompatibleDC", "ptr", 0, "ptr")
        this.hbm := DllCall("CreateDIBSection", "ptr", this.hdc, "ptr", bi, "uint", 0, "ptr*", &bits := 0, "ptr", 0, "uint", 0, "ptr")
        this.viejo := DllCall("SelectObject", "ptr", this.hdc, "ptr", this.hbm, "ptr")
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", pw, "int", ph, "int", pw * 4, "int", 0xE200B, "ptr", bits, "ptr*", &b := 0)
        this.bmp := b, this.w := pw, this.h := ph
        this.Contexto(b)
    }
    static Contexto(b) {
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", b, "ptr*", &g := 0)
        DllCall("gdiplus\GdipSetSmoothingMode", "ptr", g, "int", 4)
        DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", g, "int", 4)
        DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", g, "int", this.Suavizado())
        DllCall("gdiplus\GdipScaleWorldTransform", "ptr", g, "float", this.esc, "float", this.esc, "int", 0)
        this.g := g
    }
    ; ¿el botón principal del mouse está apretado ahora mismo? Pregunta al mouse directamente:
    ; GetKeyState contesta según el último aviso leído, y si el de «soltó» se perdió, sigue diciendo que sí
    static BotonAbajo() => DllCall("GetAsyncKeyState", "int", DllCall("GetSystemMetrics", "int", 23) ? 2 : 1, "short") < 0
    static Seccion(pw, ph, &hb, &bits) {                    ; superficie de 32 bits con su propio DC
        bi := Buffer(40, 0), NumPut("uint", 40, "int", pw, "int", -ph, "ushort", 1, "ushort", 32, bi)
        dc := DllCall("CreateCompatibleDC", "ptr", 0, "ptr")
        hb := DllCall("CreateDIBSection", "ptr", dc, "ptr", bi, "uint", 0, "ptr*", &bits := 0, "ptr", 0, "uint", 0, "ptr")
        DllCall("SelectObject", "ptr", dc, "ptr", hb)
        return dc
    }
    ; copia directa de una zona entre el lienzo y otra superficie (guarda = del lienzo hacia afuera)
    static Trae(dc, z, guarda := false) {
        DllCall("gdiplus\GdipFlush", "ptr", this.g, "int", 1), k := this.esc
        x := Max(0, Floor(z[1] * k)), y := Max(0, Floor(z[2] * k)), w := Min(this.w, Ceil((z[1] + z[3]) * k)) - x, h := Min(this.h, Ceil((z[2] + z[4]) * k)) - y
        DllCall("BitBlt", "ptr", guarda ? dc : this.hdc, "int", x, "int", y, "int", w, "int", h, "ptr", guarda ? this.hdc : dc, "int", x, "int", y, "uint", 0xCC0020)
        DllCall("GdiFlush")
    }
    ; 5: ClearType, el más nítido, solo sobre fondo opaco · 3: ajustado a los píxeles · 4: suave
    static Suavizado() => this.letra = "Suave" ? 4 : Tema.opaco ? 5 : 3
    static Limpia(c) => DllCall("gdiplus\GdipGraphicsClear", "ptr", this.g, "uint", c)
    static Pincel(c) {
        if this.pinceles.Has(c)
            return this.pinceles[c]
        if (this.pinceles.Count > 400) {
            for , p in this.pinceles
                DllCall("gdiplus\GdipDeleteBrush", "ptr", p)
            this.pinceles.Clear()
        }
        DllCall("gdiplus\GdipCreateSolidFill", "uint", c, "ptr*", &p := 0)
        return this.pinceles[c] := p
    }
    static Lapiz(c, t) {
        k := c "|" t
        if this.lapices.Has(k)
            return this.lapices[k]
        if (this.lapices.Count > 400) {
            for , p in this.lapices
                DllCall("gdiplus\GdipDeletePen", "ptr", p)
            this.lapices.Clear()
        }
        DllCall("gdiplus\GdipCreatePen1", "uint", c, "float", t, "int", 2, "ptr*", &p := 0)
        DllCall("gdiplus\GdipSetPenLineCap197819", "ptr", p, "int", 2, "int", 2, "int", 0)
        DllCall("gdiplus\GdipSetPenLineJoin", "ptr", p, "int", 2)
        return this.lapices[k] := p
    }
    static Camino(x, y, w, h, r) {
        DllCall("gdiplus\GdipCreatePath", "int", 0, "ptr*", &p := 0)
        if (Tema.redondo && r >= 4 && r <= 7)               ; controles más redondos; el borde de la ventana (8, o 7,4 con el grosor) queda
            r *= 1.75                                       ; igual, para que coincida con la esquina que pone Windows
        r := Min(r, w / 2, h / 2)
        if (r <= 0)
            DllCall("gdiplus\GdipAddPathRectangle", "ptr", p, "float", x, "float", y, "float", w, "float", h)
        else {
            d := r * 2
            for q in [[x, y, 180], [x + w - d, y, 270], [x + w - d, y + h - d, 0], [x, y + h - d, 90]]
                DllCall("gdiplus\GdipAddPathArc", "ptr", p, "float", q[1], "float", q[2], "float", d, "float", d, "float", q[3], "float", 90)
            DllCall("gdiplus\GdipClosePathFigure", "ptr", p)
        }
        return p
    }
    static Caja(x, y, w, h, r, c) {
        if (w <= 0 || h <= 0 || !(c >> 24) || this.Fuera(x, y, w, h))
            return
        p := this.Camino(x, y, w, h, r)
        DllCall("gdiplus\GdipFillPath", "ptr", this.g, "ptr", this.Pincel(c), "ptr", p)
        DllCall("gdiplus\GdipDeletePath", "ptr", p)
    }
    static Borde(x, y, w, h, r, c, t := 1) {
        if this.Fuera(x, y, w, h)
            return
        p := this.Camino(x + t / 2, y + t / 2, w - t, h - t, r - t / 2)
        if (Tema.redondo && c = Tema.P.borde && h > 8) {    ; borde de vidrio: más claro arriba, casi nada abajo
            d := Tema.P.oscuro
            DllCall("gdiplus\GdipCreateLineBrushFromRect", "ptr", this.RectF(x, y - 1, w, h + 2), "uint", d ? 0x4CFFFFFF : 0xE6FFFFFF, "uint", d ? 0x0CFFFFFF : 0x26FFFFFF, "int", 1, "int", 0, "ptr*", &b := 0)
            DllCall("gdiplus\GdipCreatePen2", "ptr", b, "float", t, "int", 2, "ptr*", &pn := 0)
            DllCall("gdiplus\GdipDrawPath", "ptr", this.g, "ptr", pn, "ptr", p)
            DllCall("gdiplus\GdipDeletePen", "ptr", pn), DllCall("gdiplus\GdipDeleteBrush", "ptr", b)
        } else
            DllCall("gdiplus\GdipDrawPath", "ptr", this.g, "ptr", this.Lapiz(c, t), "ptr", p)
        DllCall("gdiplus\GdipDeletePath", "ptr", p)
    }
    ; degradado lineal vertical (vert) u horizontal
    static Degrade(x, y, w, h, r, c1, c2, modo := 1) {
        rc := this.RectF(x - 1, y - 1, w + 2, h + 2)
        DllCall("gdiplus\GdipCreateLineBrushFromRect", "ptr", rc, "uint", c1, "uint", c2, "int", modo, "int", 0, "ptr*", &b := 0)
        p := this.Camino(x, y, w, h, r)
        DllCall("gdiplus\GdipFillPath", "ptr", this.g, "ptr", b, "ptr", p)
        DllCall("gdiplus\GdipDeletePath", "ptr", p), DllCall("gdiplus\GdipDeleteBrush", "ptr", b)
    }
    static RectF(x, y, w, h) {
        b := Buffer(16), NumPut("float", x, "float", y, "float", w, "float", h, b)
        return b
    }
    static Linea(x1, y1, x2, y2, c, t := 1) => DllCall("gdiplus\GdipDrawLine", "ptr", this.g, "ptr", this.Lapiz(c, t)
        , "float", x1, "float", y1, "float", x2, "float", y2)
    static Curva(pts, c, t) {                       ; pts: [x1, y1, x2, y2, ...]
        n := pts.Length // 2
        if (n < 2)
            return
        b := Buffer(n * 8)
        for v in pts
            NumPut("float", v, b, (A_Index - 1) * 4)
        DllCall("gdiplus\GdipDrawLines", "ptr", this.g, "ptr", this.Lapiz(c, t), "ptr", b, "int", n)
    }
    static Punto(cx, cy, r, c) => DllCall("gdiplus\GdipFillEllipse", "ptr", this.g, "ptr", this.Pincel(c)
        , "float", cx - r, "float", cy - r, "float", r * 2, "float", r * 2)
    static Aro(cx, cy, r, c, t) => DllCall("gdiplus\GdipDrawEllipse", "ptr", this.g, "ptr", this.Lapiz(c, t)
        , "float", cx - r, "float", cy - r, "float", r * 2, "float", r * 2)
    ; lo que cae fuera del recorte ni se intenta dibujar
    static Recorte(x, y, w, h) => (this.x1 := x, this.y1 := y, this.x2 := x + w, this.y2 := y + h, DllCall("gdiplus\GdipSetClipRect", "ptr", this.g, "float", x, "float", y, "float", w, "float", h, "int", 0))
    static SinRecorte() => (this.Zona(), DllCall("gdiplus\GdipResetClip", "ptr", this.g))

    static Fuente(tam, f) {
        k := tam "|" f
        if this.fuentes.Has(k)
            return this.fuentes[k]
        DllCall("gdiplus\GdipCreateFont", "ptr", this.fam[f], "float", tam, "int", f = "s" && this.negrita ? 1 : 0, "int", 2, "ptr*", &h := 0)
        return this.fuentes[k] := h
    }
    static Formato(al, corta) {
        k := al * 2 + corta
        if this.formatos.Has(k)
            return this.formatos[k]
        DllCall("gdiplus\GdipStringFormatGetGenericTypographic", "ptr*", &g := 0)
        DllCall("gdiplus\GdipCloneStringFormat", "ptr", g, "ptr*", &f := 0)
        DllCall("gdiplus\GdipSetStringFormatFlags", "ptr", f, "int", 0x5804)
        DllCall("gdiplus\GdipSetStringFormatAlign", "ptr", f, "int", al)
        DllCall("gdiplus\GdipSetStringFormatLineAlign", "ptr", f, "int", 1)
        DllCall("gdiplus\GdipSetStringFormatTrimming", "ptr", f, "int", corta ? 3 : 0)
        return this.formatos[k] := f
    }
    ; al: 0 izquierda, 1 centro, 2 derecha.  f: n normal, s seminegrita, l grande, m monoespaciada
    static Texto(t, x, y, w, h, tam, c, al := 0, f := "n", corta := false) => this.TextoC(Tr(t), x, y, w, h, tam, c, al, f, corta)
    static TextoC(t, x, y, w, h, tam, c, al := 0, f := "n", corta := false) {
        if (t = "" || this.Fuera(x, y, w, h))
            return
        t := StrReplace(t, "-", "−")
        DllCall("gdiplus\GdipDrawString", "ptr", this.g, "wstr", t, "int", -1, "ptr", this.Fuente(tam, f)
            , "ptr", this.RectF(x, y, w, h), "ptr", this.Formato(al, corta), "ptr", this.Pincel(c))
    }
    static Mide(t, tam, f := "n") => this.MideC(Tr(t), tam, f)
    static MideC(t, tam, f := "n") {
        if (t = "")
            return 0
        t := StrReplace(t, "-", "−"), r := Buffer(16, 0)
        DllCall("gdiplus\GdipMeasureString", "ptr", this.g, "wstr", t, "int", -1, "ptr", this.Fuente(tam, f)
            , "ptr", this.RectF(0, 0, 0, 0), "ptr", this.Formato(0, false), "ptr", r, "ptr", 0, "ptr", 0)
        return NumGet(r, 8, "float")
    }

    ; ── Iconos de línea en una grilla de 24×24 ─────────────────────────
    ; P polilínea · C círculo · D punto · R rectángulo redondeado · A arco
    static dib := Map(
        "mon", "C 12 12 9|P 15 8.8 13.4 7.6 10.8 7.6 9.2 9 9.4 10.8 14.6 13.2 14.8 15 13.2 16.4 10.6 16.4 9 15.2|P 12 5.8 12 18.2",
        "info", "R 3 4 18 12.5 2|P 8.5 20.5 15.5 20.5|P 12 16.5 12 20.5",
        "geo", "P 3 20 13 20 8 10.5 3 20|C 16 8 5|P 12.5 20 21 20 21 15.5",
        "fis", "P 13 2.5 5 13.5 11.5 13.5 10.5 21.5 19 10 12.5 10 13 2.5",
        "calc", "R 4 2.5 16 19 3|P 8 7 16 7|D 8.5 12 1.1|D 12 12 1.1|D 15.5 12 1.1|D 8.5 16.5 1.1|D 12 16.5 1.1|D 15.5 16.5 1.1",
        "sci", "P 18 7.5 18 4 6 4 13 12 6 20 18 20 18 16.5",
        "prog", "P 8 7 3 12 8 17|P 16 7 21 12 16 17|P 13.7 4.5 10.3 19.5",
        "graf", "P 3 3 3 21 21 21|P 6.5 16 10.5 10 14.5 13 20 5",
        "ecu", "P 4 5 11 13|P 11 5 4 13|P 14.5 7.5 21 7.5|P 14.5 11.5 21 11.5|P 4 19 21 19",
        "mat", "P 8 3 4 3 4 21 8 21|P 16 3 20 3 20 21 16 21|D 9.5 8.5 1.2|D 14.5 8.5 1.2|D 9.5 15.5 1.2|D 14.5 15.5 1.2",
        "est", "P 5 20 5 13|P 12 20 12 4|P 19 20 19 9",
        "conv", "P 4 8 20 8|P 16 4 20 8 16 12|P 20 16 4 16|P 8 12 4 16 8 20",
        "fin", "P 19 5 5 19|C 7 7 2.6|C 17 17 2.6",
        "fecha", "R 3 4.5 18 16.5 2.5|P 3 10 21 10|P 8 2.5 8 6.5|P 16 2.5 16 6.5",
        "num", "P 4 9 20.5 9|P 3.5 15 20 15|P 10 3.5 8 20.5|P 16 3.5 14 20.5",
        "ajus", "P 3 7 13 7|P 19 7 21 7|C 16 7 2.6|P 3 17 5 17|P 11 17 21 17|C 8 17 2.6",
        "panel", "R 3 4 18 16 2.5|P 9 4 9 20",
        "hist", "C 12 12 9|P 12 7 12 12 15.5 14",
        "pin", "P 12 16.5 12 21.5|P 8 3 16 3|P 9 3 9 10 5.5 14 5.5 16.5 18.5 16.5 18.5 14 15 10 15 3",
        "min", "P 5 12 19 12", "maxi", "R 5 5 14 14 2", "rest", "R 4 8 12 12 2|P 9 4.5 17.5 4.5 19.5 6.5 19.5 15",
        "cerrar", "P 6 6 18 18|P 18 6 6 18", "ok", "P 4 12.5 9.5 18 20 6.5",
        "abajo", "P 7 9.5 12 14.5 17 9.5", "combo", "P 8 9 12 5 16 9|P 8 15 12 19 16 15",
        "copia", "R 8 8 13 13 2.5|P 4.5 16 3 14.5 3 4.5 4.5 3 14.5 3 16 4.5",
        "borra", "P 3.5 6 20.5 6|P 9 6 9 3 15 3 15 6|P 5.5 6 6.5 21 17.5 21 18.5 6|P 10 11 10 16.5|P 14 11 14 16.5",
        "mas", "P 12 5 12 19|P 5 12 19 12", "menos", "P 5 12 19 12",
        "casa", "P 4 10.5 12 3.5 20 10.5 20 20.5 4 20.5 4 10.5|P 9.5 20.5 9.5 13.5 14.5 13.5 14.5 20.5",
        "atras", "P 21 5 9 5 3 12 9 19 21 19 21 5|P 12 9.5 17 14.5|P 17 9.5 12 14.5")
    static Icono(n, x, y, tam, c, t := 1.6) {
        if this.Fuera(x, y, tam, tam)
            return
        if !this.iconos.Has(n) {
            r := []
            loop parse this.dib[n], "|"
                r.Push(StrSplit(A_LoopField, " "))
            this.iconos[n] := r
        }
        k := tam / 24
        for q in this.iconos[n]
            switch q[1] {
                case "P":
                    pts := []
                    loop q.Length - 1
                        pts.Push((A_Index & 1 ? x : y) + q[A_Index + 1] * k)
                    this.Curva(pts, c, t)
                case "C": this.Aro(x + q[2] * k, y + q[3] * k, q[4] * k, c, t)
                case "D": this.Punto(x + q[2] * k, y + q[3] * k, q[4] * k, c)
                case "R":
                    p := this.Camino(x + q[2] * k, y + q[3] * k, q[4] * k, q[5] * k, q[6] * k)
                    DllCall("gdiplus\GdipDrawPath", "ptr", this.g, "ptr", this.Lapiz(c, t), "ptr", p)
                    DllCall("gdiplus\GdipDeletePath", "ptr", p)
            }
    }
    static CreaHIcon(lado, acento) {
        g0 := this.g, e0 := this.esc, this.esc := lado / 32
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", lado, "int", lado, "int", 0, "int", 0x26200A, "ptr", 0, "ptr*", &b := 0)
        this.Contexto(b)
        this.Caja(3, 1, 26, 30, 6, 0xFF2B2B2B), this.Borde(3, 1, 26, 30, 6, 0x60FFFFFF)
        this.Caja(7, 5, 18, 7, 2, 0xFF000000 | acento)
        loop 9
            this.Caja(7 + Mod(A_Index - 1, 3) * 6.6, 15 + (A_Index - 1) // 3 * 4.6, 4.8, 3.2, 1, A_Index = 9 ? 0xFF000000 | acento : 0xD0FFFFFF)
        DllCall("gdiplus\GdipCreateHICONFromBitmap", "ptr", b, "ptr*", &h := 0)
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", this.g), DllCall("gdiplus\GdipDisposeImage", "ptr", b)
        this.g := g0, this.esc := e0
        return h
    }
}

; ══════════════════════════ TEMA Y MATERIALES ═════════════════════════
class Tema {
    static materiales := ["Mica", "Mica Alt", "Acrílico", "Sólido", "HyperGlass"]
    static material := "Acrílico", modo := "Sistema", acento := "Sistema"
    static colores := Map("Celeste", [0x60CDFF, 0x005FB8], "Menta", [0x6CD9B0, 0x0B7A55], "Violeta", [0xC4A7FF, 0x6B3FC4]
        , "Rosa", [0xFF9CC8, 0xB8306F], "Naranja", [0xFFB26B, 0xB0530A], "Rojo", [0xFF99A4, 0xC42B1C], "Amarillo", [0xF9D65C, 0x7A5C00])
    static ordenCol := ["Sistema", "Celeste", "Menta", "Violeta", "Rosa", "Naranja", "Rojo", "Amarillo"]
    static P := {}, opaco := false, falso := false, motor := "Automático", falla := false, intens := "Normal", plano := false, tono := "Predeterminado", tonos := ["Predeterminado", "Grafito"]
    ; HyperGlass: los mismos ajustes que rustyfiles, de 0 a 100
    static vivo := true, escarcha := 52, tinte := 50, refraccion := 67, saturacion := 62, capa := 50, refMax := true, congela := true, vidrioWin := true, redondo := false
    ; los mismos valores de fábrica que rustyfiles
    static vidrioD := Map("escarcha", 52, "tinte", 50, "refraccion", 67, "saturacion", 62, "capa", 50), vidrioL := Map("vivo", 1, "refMax", 1, "congela", 1, "vidrioWin", 1)
    static LeeVidrio(L) {                                   ; L: (clave, valor si no está) => valor guardado
        for k, d in this.vidrioD
            try this.%k% := Max(0, Min(100, Integer(L(k, d))))
        for k, d in this.vidrioL
            this.%k% := L(k, d) = 1
    }
    static GuardaVidrio(d) {                                ; agrega al mapa de config lo del vidrio
        for k in this.vidrioD
            d[k] := this.%k%
        for k in this.vidrioL
            d[k] := this.%k% ? 1 : 0
    }

    static Col(rgb, a) => (Round(a * 255) << 24) | rgb
    static Mezcla(c1, c2, t) {
        r := 0
        for sh in [24, 16, 8, 0]
            a := c1 >> sh & 255, b := c2 >> sh & 255, r |= Round(a + (b - a) * t) << sh
        return r
    }
    static EsOscuro() {
        if (this.modo != "Sistema")
            return this.modo = "Oscuro"
        return !RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "AppsUseLightTheme", 0)
    }
    static Acentos() {
        if (this.acento != "Sistema")
            return this.colores[this.acento]
        try {
            h := RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent", "AccentPalette")
            if (StrLen(h) >= 40)
                return [Integer("0x" SubStr(h, 9, 6)), Integer("0x" SubStr(h, 33, 6))]
        }
        return this.colores["Celeste"]
    }
    static Arma() {
        d := this.EsOscuro(), ac := this.Acentos()[d ? 1 : 2]
        C := ObjBindMethod(this, "Col"), t := d ? 0xFFFFFF : 0
        vidrio := this.material = "HyperGlass"
        this.redondo := vidrio && !this.plano               ; HyperGlass: controles más redondos y con borde de vidrio
        lum := (0.299 * (ac >> 16 & 255) + 0.587 * (ac >> 8 & 255) + 0.114 * (ac & 255))
        it := this.intens = "Más transparente" ? 0.55 : this.intens = "Más opaco" ? 1.6 : 1
        cp := this.capa / 100
        ; tonos lisos oscuros: ventana, panel y menús. Los mismos que usa rustyfiles cuando Windows no muestra la transparencia
        liso := this.tono = "Grafito" ? [0xFF202226, 0xFF1A1C1F, 0xFF2A2C2F] : this.plano && this.material = "Acrílico" ? [0xFF2D2D2D, 0xFF222222, 0xFF2F2F2F] : [0xFF202020, 0xFF1B1B1B, 0xFF2C2C2C]
        this.P := {
            oscuro: d,
            fondo: this.plano ? (d ? liso[1] : 0xFFEEF1F5) : C(d ? (this.tono = "Grafito" ? 0x202226 : 0x202020) : 0xF3F3F3, Min(0.95, it * (vidrio ? (this.win ? this.tinte / 100 * 0.4 : (d ? 0.32 : 0.44) * this.capa / 100) : d ? 0.40 : 0.30))),
            panel: this.plano ? (d ? liso[2] : 0xFFFAFBFD) : C(d ? 0x141414 : 0xFFFFFF, Min(0.95, it * (vidrio ? 0.80 * this.capa / 100 : d ? 0.45 : 0.50))),
            tarjeta: d ? liso[3] : 0xFFF9F9F9,
            borde: C(t, d ? 0.08 : 0.09), divisor: C(t, 0.07),
            texto: C(t, d ? 0.97 : 0.92), texto2: C(t, d ? 0.82 : 0.70), texto3: C(t, d ? 0.60 : 0.55),
            sobre: C(t, d ? 0.07 : 0.045), aprieta: C(t, d ? 0.12 : 0.08), sel: C(t, d ? 0.09 : 0.065),
            ; HyperGlass: la capa de superficie decide cuánto tapan el vidrio las tarjetas, los botones y los campos
            num: vidrio && !this.plano ? (d ? C(0x3C3C3C, 0.08 + cp * 0.72) : C(0xFFFFFF, 0.25 + cp * 0.65)) : d ? C(0xFFFFFF, 0.085) : C(0xFFFFFF, 0.78),
            fun: vidrio && !this.plano ? (d ? C(0x2C2C2C, cp * 0.75) : C(0xFFFFFF, 0.10 + cp * 0.70)) : d ? C(0xFFFFFF, 0.042) : C(0xFFFFFF, 0.40),
            campo: vidrio && !this.plano ? (d ? C(0x161616, 0.10 + cp * 0.65) : C(0xFFFFFF, 0.30 + cp * 0.60)) : d ? C(0, 0.24) : C(0xFFFFFF, 0.75),
            acento: C(ac, 1), acento2: C(ac, d ? 0.20 : 0.14), acSel: C(ac, 0.35),
            enAcento: lum > 145 ? C(0, 0.90) : 0xFFFFFFFF, peligro: d ? 0xFFFF99A4 : 0xFFC42B1C,
            series: d ? [0xFF000000 | ac, 0xFFFFB26B, 0xFFC4A7FF, 0xFF7FE0A0] : [0xFF000000 | ac, 0xFFC2570C, 0xFF6B3FC4, 0xFF15803D]
        }
    }
    static Dwm(h, atr, v) {
        try return DllCall("dwmapi\DwmSetWindowAttribute", "ptr", h, "int", atr, "uint*", v, "int", 4, "int")
        return -1
    }
    static win := false, porque := "", entera := false, velo := false, opacoBase := false
    ; Velo: mientras la ventana aparece o vuelve de minimizada, el acrílico de Windows todavía no está
    ; listo y DWM muestra blanco. Ese momento se cubre con el fondo liso del programa, y el vidrio
    ; se prende recién cuando la ventana ya está en su lugar.
    static Margen(h) {
        mg := Buffer(16, 0)
        if (this.entera && !this.velo)
            NumPut("int", -1, "int", -1, "int", -1, "int", -1, mg)
        else
            NumPut("int", 1, mg, 8)
        try DllCall("dwmapi\DwmExtendFrameIntoClientArea", "ptr", h, "ptr", mg)
    }
    static UsaWindows() => this.material = "HyperGlass" && this.win
    static SinTransp() => !RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "EnableTransparency", 1)
    static acentoActivo := false
    static Compo(h, estado, color) {                       ; desenfoque nativo de Windows 10/11
        ac := Buffer(16, 0), NumPut("int", estado, "int", 0, "uint", color, "int", 0, ac)
        d := Buffer(A_PtrSize * 3, 0)
        NumPut("int", 19, d), NumPut("ptr", ac.Ptr, d, A_PtrSize), NumPut("ptr", 16, d, A_PtrSize * 2)
        try {
            if DllCall("user32\SetWindowCompositionAttribute", "ptr", h, "ptr", d)
                this.acentoActivo := estado != 0
        }
    }
    static Aplica(h) {
        comp := Integer(StrSplit(A_OSVersion, ".")[3]), m := this.material
        ; Igual que RustyFiles: si Windows no muestra transparencias, todos menos HyperGlass usan el mismo tono liso
        this.plano := m = "Sólido" || m != "HyperGlass" && this.motor = "Automático" && (this.falla || this.SinTransp() || comp < (m = "Acrílico" ? 17134 : 22000))
        if (m = "Acrílico" && this.motor = "Automático")   ; igual que en rustyfiles: el acrílico es un gris liso, sin nada atrás
            this.plano := true
        ; HyperGlass con el motor de Windows: el desenfoque lo pone Windows, con la placa de video. En Windows 11 22H2
        ; o más nuevo, su acrílico; antes, el de Windows 10 si este programa lo tiene. Si no, el vidrio propio
        this.win := m = "HyperGlass" && this.vidrioWin && this.motor = "Automático" && !this.SinTransp() && (comp >= 22621 || comp >= 17134 && this.HasMethod("Compo"))
        this.porque := !this.vidrioWin ? "" : this.win ? (comp >= 22621 ? "Acrílico de Windows 11 (compilación " comp ")" : "Acrílico de Windows 10 (compilación " comp ")")
            : this.SinTransp() ? "Los efectos de transparencia de Windows están apagados: se usa el propio"
            : this.motor != "Automático" ? "El origen del efecto no está en Automático: se usa el propio"
            : "Esta versión de Windows (compilación " comp ") no lo tiene: se usa el propio"
        this.Arma(), d := this.P.oscuro
        this.Dwm(h, 20, d), this.Dwm(h, 33, 2)              ; barra oscura, esquinas redondeadas
        this.Dwm(h, 35, 0xFFFFFFFE)                         ; sin el color de acento de Windows en la franja del título
        this.Dwm(h, 34, m = "HyperGlass" ? 0xFFFFFFFE : 0xFFFFFFFF)     ; HyperGlass: sin el borde fino de Windows, el programa dibuja el suyo
        this.opaco := this.plano
        tipo := m = "Mica" ? 2 : m = "Acrílico" ? 3 : m = "Mica Alt" ? 4 : 1
        if this.acentoActivo
            this.Compo(h, 0, 0)
        entera := false
        ; HyperGlass con el motor de Windows: el desenfoque lo pone Windows (con la placa de video). Si Windows
        ; no muestra transparencias, o es muy viejo, usa el vidrio propio
        this.falso := m != "Sólido" && (this.motor = "Fondo de pantalla" || this.motor = "Automático" && m = "HyperGlass" && !this.win)
        if (this.falso || this.plano)
            tipo := 0, m := ""
        ; En 11 22H2+ pedir Desktop Acrylic como en las otras ventanas.
        ; Si DWM rechaza el atributo, se sigue por la ruta de compatibilidad.
        if (comp >= 22621 && (this.win || tipo > 1) && this.Dwm(h, 38, this.win ? 3 : tipo) = 0)
            entera := true
        else {
            if (comp >= 22621)
                this.Dwm(h, 38, 1)
            if (comp >= 22000)
                this.Dwm(h, 1029, tipo = 2 || tipo = 4)
            if (comp >= 22000 && (tipo = 2 || tipo = 4))
                entera := true
            else if (m = "HyperGlass" && comp >= 17134)
                this.Compo(h, 4, d ? 0x18181818 : 0x18FFFFFF)
            else if (m = "Acrílico" && comp >= 17134 && !this.plano)
                this.Compo(h, 4, d ? 0x40202020 : 0x40F3F3F3)
            else
                this.opaco := !this.falso                   ; Windows sin este material: fondo sólido
        }
        this.entera := entera, this.opacoBase := this.opaco
        if (entera && this.velo)
            this.opaco := true
        this.Margen(h)
        DllCall("SendMessageW", "ptr", h, "uint", 0x86, "ptr", 1, "ptr", -1)     ; activa: si no, Windows pinta el material gris liso
        if (h = App.hwnd)
            Papel.Afinidad(h), App.PonPincel()
    }
}

; ══════════════════════════ FONDO BORROSO PROPIO ══════════════════════
; Se usa cuando Windows no muestra sus materiales: desenfoca el fondo de pantalla.
class Papel {
    static bmp := 0, clave := "", mon := [0, 0, 1, 1]
    static Ruta() {
        a := A_AppData "\Microsoft\Windows\Themes\TranscodedWallpaper"
        if FileExist(a)
            return a
        b := Buffer(1040, 0), DllCall("SystemParametersInfoW", "uint", 0x73, "uint", 520, "ptr", b, "uint", 0)
        return StrGet(b)
    }
    static Prepara(h) {                                     ; una copia chica y borrosa del fondo, del tamaño del monitor / 4
        mi := Buffer(40, 0), NumPut("uint", 40, mi)
        DllCall("GetMonitorInfoW", "ptr", DllCall("MonitorFromWindow", "ptr", h, "uint", 2, "ptr"), "ptr", mi)
        x := NumGet(mi, 4, "int"), y := NumGet(mi, 8, "int"), w := NumGet(mi, 12, "int") - x, al := NumGet(mi, 16, "int") - y
        k := x "|" y "|" w "|" al "|" Tema.material
        if (k = this.clave)
            return
        if this.bmp
            DllCall("gdiplus\GdipDisposeImage", "ptr", this.bmp)
        this.clave := k, this.mon := [x, y, w, al], im := 0, f := Tema.material = "HyperGlass" ? 14 : Tema.material = "Acrílico" ? 28 : 60
        sw := Max(4, w // f), sh := Max(4, al // f)
        ch := this.Nuevo(sw, sh, &g)
        c := DllCall("GetSysColor", "int", 1, "uint")
        DllCall("gdiplus\GdipGraphicsClear", "ptr", g, "uint", 0xFF000000 | (c & 255) << 16 | c & 0xFF00 | c >> 16 & 255)
        if ((r := this.Ruta()) != "" && FileExist(r) && !DllCall("gdiplus\GdipCreateBitmapFromFile", "wstr", r, "ptr*", &im) && im) {
            DllCall("gdiplus\GdipGetImageWidth", "ptr", im, "uint*", &iw := 0), DllCall("gdiplus\GdipGetImageHeight", "ptr", im, "uint*", &ih := 0)
            e := Max(sw / iw, sh / ih)                      ; ajuste «Rellenar»
            this.Copia(g, im, (sw - iw * e) / 2, (sh - ih * e) / 2, iw * e, ih * e, 0, 0, iw, ih)
            DllCall("gdiplus\GdipDisposeImage", "ptr", im)
        }
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", g)
        this.bmp := this.Nuevo(w // 4, al // 4, &g), this.Copia(g, ch, 0, 0, w // 4, al // 4, 0, 0, sw, sh)
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", g), DllCall("gdiplus\GdipDisposeImage", "ptr", ch)
    }
    static Nuevo(w, h, &g) {
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", w, "int", h, "int", 0, "int", 0xE200B, "ptr", 0, "ptr*", &b := 0)
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", b, "ptr*", &g := 0)
        DllCall("gdiplus\GdipSetInterpolationMode", "ptr", g, "int", 7), DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", g, "int", 4)
        return b
    }
    static Copia(g, im, x, y, w, h, sx, sy, sw, sh) {
        DllCall("gdiplus\GdipCreateImageAttributes", "ptr*", &a := 0), DllCall("gdiplus\GdipSetImageAttributesWrapMode", "ptr", a, "int", 3, "uint", 0, "int", 0)
        DllCall("gdiplus\GdipDrawImageRectRect", "ptr", g, "ptr", im, "float", x, "float", y, "float", w, "float", h
            , "float", sx, "float", sy, "float", sw, "float", sh, "int", 2, "ptr", a, "ptr", 0, "ptr", 0)
        DllCall("gdiplus\GdipDisposeImageAttributes", "ptr", a)
    }
    static hdc := 0, hbm := 0, jdc := 0, jbm := 0, jw := 0, jh := 0, lista := ""
    static Monitor(h) {
        mi := Buffer(40, 0), NumPut("uint", 40, mi)
        DllCall("GetMonitorInfoW", "ptr", DllCall("MonitorFromWindow", "ptr", h, "uint", 2, "ptr"), "ptr", mi)
        return NumGet(mi, 4, "int") "|" NumGet(mi, 8, "int") "|" NumGet(mi, 12, "int") "|" NumGet(mi, 16, "int")
    }
    static Completa() {                                     ; el fondo borroso y teñido, a tamaño real
        if this.Vivo() {                                    ; HyperGlass en vivo: lo de atrás se copia de la pantalla
            this.mon := StrSplit(this.Monitor(App.hwnd), "|"), this.mon[3] -= this.mon[1], this.mon[4] -= this.mon[2]
            if this.hdc
                DllCall("DeleteDC", "ptr", this.hdc), DllCall("DeleteObject", "ptr", this.hbm)
            this.hdc := Gfx.Seccion(this.mon[3], this.mon[4], &hb, &bits), this.hbm := hb, this.hbits := bits
            ; hasta que llegue la primera copia: el tono del tema, no negro
            DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", this.mon[3], "int", this.mon[4], "int", this.mon[3] * 4, "int", 0xE200B, "ptr", bits, "ptr*", &im := 0)
            DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", im, "ptr*", &g := 0)
            DllCall("gdiplus\GdipGraphicsClear", "ptr", g, "uint", Tema.P.oscuro ? 0xFF1C1C1C : 0xFFF3F3F3)
            DllCall("gdiplus\GdipDeleteGraphics", "ptr", g), DllCall("gdiplus\GdipDisposeImage", "ptr", im)
            this.clave := "vivo", this.reg := "", this.kPrev := ""
            return
        }
        this.Prepara(App.hwnd), w := this.mon[3], h := this.mon[4]
        if this.hdc
            DllCall("DeleteDC", "ptr", this.hdc), DllCall("DeleteObject", "ptr", this.hbm)
        this.hdc := Gfx.Seccion(w, h, &hb, &bits), this.hbm := hb, this.hbits := bits
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", w, "int", h, "int", w * 4, "int", 0xE200B, "ptr", bits, "ptr*", &im := 0)
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", im, "ptr*", &g := 0)
        DllCall("gdiplus\GdipSetInterpolationMode", "ptr", g, "int", 3), DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", g, "int", 4)
        this.Copia(g, this.bmp, 0, 0, w, h, 0, 0, w // 4, h // 4)
        d := Tema.P.oscuro, m := Tema.material
        q := m = "Mica" ? [0x202020, 0.62, 0xF3F3F3, 0.66] : m = "Mica Alt" ? [0x101010, 0.42, 0xDADADA, 0.55] : m = "Acrílico" ? [0x2C2C2C, 0.28, 0xFCFCFC, 0.36] : [0x101010, 0.05, 0xFFFFFF, 0.08]
        DllCall("gdiplus\GdipFillRectangle", "ptr", g, "ptr", Gfx.Pincel(Tema.Col(q[d ? 1 : 3], q[d ? 2 : 4])), "float", 0, "float", 0, "float", w, "float", h)
        DllCall("gdiplus\GdipFlush", "ptr", g, "int", 1), DllCall("gdiplus\GdipDeleteGraphics", "ptr", g), DllCall("gdiplus\GdipDisposeImage", "ptr", im)
    }
    ; px, py: posición en pantalla para la que se arma (si no, la actual)
    static Junta(x, y, w, h, px := "", py := "") {          ; fondo + interfaz de una zona. Devuelve el DC listo para mostrar
        Critical
        if (this.ocupado || this.juntando) && this.jdc      ; se metió en el medio de otra: usa lo que ya está armado
            return this.jdc
        this.juntando := true
        try
            return this.Junta2(x, y, w, h, px, py)
        finally
            this.juntando := false
    }
    static juntando := false
    static Junta2(x, y, w, h, px, py) {
        k := this.Llave(App.hwnd)
        if (k != this.lista || this.clave = "")
            this.Completa(), this.lista := k
        if (this.jw != Gfx.w || this.jh != Gfx.h) {
            if this.jdc
                DllCall("DeleteDC", "ptr", this.jdc), DllCall("DeleteObject", "ptr", this.jbm)
            this.jdc := Gfx.Seccion(Gfx.w, Gfx.h, &hb, &bits), this.jbm := hb, this.jw := Gfx.w, this.jh := Gfx.h
        }
        if (px = "")
            b := Buffer(8, 0), DllCall("ClientToScreen", "ptr", App.hwnd, "ptr", b), px := NumGet(b, 0, "int"), py := NumGet(b, 4, "int")
        if (this.Vivo() && !this.moviendo && this.reg != px "|" py "|" Gfx.w "|" Gfx.h "|" this.Ajustes())
            this.Captura(px, py)
        sx := px - this.mon[1] + x, sy := py - this.mon[2] + y
        if (sx < 0 || sy < 0 || sx + w > this.mon[3] || sy + h > this.mon[4])
            DllCall("PatBlt", "ptr", this.jdc, "int", x, "int", y, "int", w, "int", h, "uint", 0x42)
        DllCall("BitBlt", "ptr", this.jdc, "int", x, "int", y, "int", w, "int", h, "ptr", this.hdc, "int", sx, "int", sy, "uint", 0xCC0020)
        DllCall("gdi32\GdiAlphaBlend", "ptr", this.jdc, "int", x, "int", y, "int", w, "int", h, "ptr", Gfx.hdc, "int", x, "int", y, "int", w, "int", h, "uint", 0x01FF0000)
        return this.jdc
    }
    ; ── HyperGlass en vivo: copia lo que hay detrás de la ventana (íconos y otras ventanas) ──
    ; La ventana se excluye de las capturas de pantalla, así la copia muestra lo que tapa.
    static hbits := 0, reg := "", kPrev := "", fVive := 0, fuente := 0
    static cdc := 0, cbm := 0, cw := 0, ch := 0, sdc := 0, sbm := 0, sbits := 0, sAw := 0, sAh := 0, tdc := 0, tbm := 0, prev := Buffer(0), ocupado := false
    static vivoOk := Integer(StrSplit(A_OSVersion, ".")[3]) >= 19041          ; Windows 10 2004 o posterior
    static Llave(h) => this.Monitor(h) "|" Tema.material "|" Tema.P.oscuro "|" (this.Vivo() ? 1 : 0)      ; si cambia, hay que rehacer el fondo
    static Vivo() => this.vivoOk && Tema.vivo && Tema.falso && Tema.material = "HyperGlass"
    ; Para copiar lo de atrás, la ventana se saca de las capturas (afinidad). Solo se hace mientras
    ; el vidrio se está actualizando: si la ventana no está al frente, o justo antes de una captura
    ; de pantalla (Win+Mayús+S o Impr Pant), se vuelve a mostrar con la última imagen del vidrio.
    static afin := false, afinT := 0, pausa := 0, conTeclas := false      ; ojo: «teclas» chocaría con el método Teclas
    static PonAfin(h, on) {
        if (on = this.afin)
            return true
        if this.fuente                                      ; pruebas: no hace falta sacarla de las capturas
            return (this.afin := on, true)
        if !DllCall("SetWindowDisplayAffinity", "ptr", h, "uint", on ? 0x11 : 0) {
            if on
                this.vivoOk := false                        ; este Windows no lo deja: queda el fondo de pantalla
            return false
        }
        this.afin := on, this.afinT := A_TickCount + 150    ; Windows tarda un par de cuadros en aplicarlo
        return true
    }
    static moviendo := false, conMover := false
    static MMover(w, l, m, h) {                             ; 0x231 empieza a arrastrar · 0x232 lo suelta
        if (h != App.hwnd || !this.Vivo())
            return
        Critical
        b := Buffer(8, 0), DllCall("ClientToScreen", "ptr", h, "ptr", b), px := NumGet(b, 0, "int"), py := NumGet(b, 4, "int")
        if (m = 0x231) {
            this.moviendo := false
            ; (se probó copiar en cada movimiento: con el procesador no llega a tiempo, quedan copias fantasma y se traba)
            if this.Captura(px, py, true)                   ; todo el monitor de una vez; si no se pudo, sigue copiando en cada movimiento
                this.moviendo := true, this.kPrev := ""
        } else if this.moviendo {
            this.moviendo := false, this.reg := "", this.kPrev := ""
            this.Junta(0, 0, Gfx.w, Gfx.h, px, py)          ; vuelve a copiar solo lo de atrás, con la refracción
            dc := DllCall("GetDCEx", "ptr", h, "ptr", 0, "uint", 0xA, "ptr")
            DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Gfx.w, "int", Gfx.h, "ptr", this.jdc, "int", 0, "int", 0, "uint", 0xCC0020)
            DllCall("ReleaseDC", "ptr", h, "ptr", dc)
        }
    }
    static PuedeCopiar() => this.fuente || this.afin && A_TickCount >= this.afinT
    static Afinidad(h) {
        on := this.Vivo()
        if (on && !this.PonAfin(h, true))
            on := false
        if (!on && !this.fuente)                            ; sin vidrio propio: siempre vuelve a salir en las capturas
            DllCall("SetWindowDisplayAffinity", "ptr", h, "uint", 0), this.afin := false
        if !this.fVive
            this.fVive := ObjBindMethod(this, "Vive")
        SetTimer(this.fVive, on ? 120 : 0), this.clave := "", this.reg := "", this.Teclas(on)
        if (on && !this.conMover)
            OnMessage(0x231, ObjBindMethod(this, "MMover")), OnMessage(0x232, ObjBindMethod(this, "MMover")), this.conMover := true
    }
    static Teclas(on) {                                     ; atajos de captura de pantalla de Windows
        if (on = this.conTeclas)
            return
        for t in ["$#+s", "$PrintScreen", "$#PrintScreen", "$!PrintScreen"]
            try Hotkey(t, ObjBindMethod(this, "Foto", SubStr(t, 2)), on ? "On" : "Off")
        this.conTeclas := on
    }
    static Foto(tecla, *) {                                 ; antes de la captura, la ventana vuelve a aparecer
        this.pausa := A_TickCount + 3000
        if this.afin {
            this.PonAfin(App.hwnd, false)
            loop 2
                try DllCall("dwmapi\DwmFlush")
        }
        SendInput(tecla = "#+s" ? "{Blind}s" : "{Blind}{PrintScreen}")
    }
    static Ajustes() => Tema.escarcha "|" Tema.tinte "|" Tema.refraccion "|" Tema.saturacion "|" Tema.capa "|" Tema.P.oscuro "|" Tema.tono "|" (Tema.refMax && DllCall("IsZoomed", "ptr", App.hwnd))
    static Vive() {                                         ; cada 120 ms: si cambió lo de atrás, lo vuelve a mostrar
        Critical                                            ; sin esto, un dibujo podía meterse en el medio y cambiar las superficies que se están usando
        h := App.hwnd
        if (!this.Vivo() || !Gfx.g || !DllCall("IsWindowVisible", "ptr", h) || DllCall("IsIconic", "ptr", h))
            return
        if (A_TickCount < this.pausa)                      ; se está sacando una captura de pantalla
            return
        if (Tema.congela && DllCall("GetForegroundWindow", "ptr") != h)
            return this.PonAfin(h, false)                   ; congelado: no copia nada, así que puede salir en las capturas
        if !this.afin
            return this.PonAfin(h, true)                    ; volvió al frente: la saca de las capturas y espera a que se aplique
        if (App.pintando || App.sucio != "" || GetKeyState("LButton", "P") && App.HasOwnProp("arrastre") && App.arrastre)
            return
        b := Buffer(8, 0), DllCall("ClientToScreen", "ptr", h, "ptr", b), px := NumGet(b, 0, "int"), py := NumGet(b, 4, "int")
        if (this.Llave(h) != this.lista || this.clave = "")
            return App.Refresca()
        if !this.Captura(px, py)
            return
        this.Junta(0, 0, Gfx.w, Gfx.h, px, py)
        dc := DllCall("GetDCEx", "ptr", h, "ptr", 0, "uint", 0xA, "ptr")
        DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Gfx.w, "int", Gfx.h, "ptr", this.jdc, "int", 0, "int", 0, "uint", 0xCC0020)
        DllCall("ReleaseDC", "ptr", h, "ptr", dc)
    }
    static Suelta(dc, bm) {
        if dc
            DllCall("DeleteDC", "ptr", dc), DllCall("DeleteObject", "ptr", bm)
    }
    ; Copia la zona de la ventana (con margen), la desenfoca, la tiñe y la deja en el fondo.
    ; Devuelve false si lo de atrás no cambió desde la última vez.
    static Captura(px, py, todo := false) {
        Critical
        if this.ocupado                                     ; nunca dos a la vez: la segunda usaría superficies que la primera está cambiando
            return false
        this.ocupado := true
        try
            return this.Captura2(px, py, todo)
        finally
            this.ocupado := false
    }
    ; todo: copia el monitor entero (al empezar a arrastrar), para mover la ventana sin volver a copiar
    static Captura2(px, py, todo := false) {
        if !this.PuedeCopiar()                              ; la ventana todavía sale en la pantalla copiada: se copiaría a sí misma
            return false
        mx := this.mon[1], my := this.mon[2], ww := Gfx.w, wh := Gfx.h, m := 64
        x0 := Max(mx, px - m), y0 := Max(my, py - m), x1 := Min(mx + this.mon[3], px + ww + m), y1 := Min(my + this.mon[4], py + wh + m)
        if todo
            x0 := mx, y0 := my, x1 := mx + this.mon[3], y1 := my + this.mon[4]
        rw := x1 - x0, rh := y1 - y0
        if (rw <= 0 || rh <= 0)
            return false
        if (rw > this.cw || rh > this.ch)
            this.Suelta(this.cdc, this.cbm), this.cw := Max(rw, this.cw), this.ch := Max(rh, this.ch), this.cdc := Gfx.Seccion(this.cw, this.ch, &hb, &bits), this.cbm := hb
        pan := this.fuente || DllCall("GetDC", "ptr", 0, "ptr")              ; fuente: solo para las pruebas
        DllCall("BitBlt", "ptr", this.cdc, "int", 0, "int", 0, "int", rw, "int", rh, "ptr", pan, "int", x0, "int", y0, "uint", 0x40CC0020)
        if !this.fuente
            DllCall("ReleaseDC", "ptr", 0, "ptr", pan)
        ; se trabaja a la mitad del tamaño: alcanza para el desenfoque y es cuatro veces más rápido
        sw := Max(2, Ceil(rw / 2)), sh := Max(2, Ceil(rh / 2))
        if (sw > this.sAw || sh > this.sAh) {                ; solo cambia si la zona crece, nunca al mover la escarcha
            aw := Max(sw, Ceil(this.cw / 2) + 2), ah := Max(sh, Ceil(this.ch / 2) + 2)
            this.Suelta(this.sdc, this.sbm), this.Suelta(this.tdc, this.tbm), this.sdc := this.tdc := 0
            this.sdc := Gfx.Seccion(aw, ah, &hb, &bits), this.sbm := hb, this.sbits := bits
            this.tdc := Gfx.Seccion(aw, ah, &hb2, &bits2), this.tbm := hb2
            if (!bits || !bits2) {
                this.Suelta(this.sdc, this.sbm), this.Suelta(this.tdc, this.tbm), this.sdc := this.tdc := this.sAw := this.sAh := 0
                return false
            }
            this.sAw := aw, this.sAh := ah, this.prev := Buffer(aw * ah * 4, 0)
        }
        DllCall("SetStretchBltMode", "ptr", this.sdc, "int", 4), DllCall("SetBrushOrgEx", "ptr", this.sdc, "int", 0, "int", 0, "ptr", 0)
        DllCall("StretchBlt", "ptr", this.sdc, "int", 0, "int", 0, "int", sw, "int", sh, "ptr", this.cdc, "int", 0, "int", 0, "int", rw, "int", rh, "uint", 0xCC0020)
        DllCall("GdiFlush")
        aj := this.Ajustes(), k := x0 "|" y0 "|" rw "|" rh "|" px "|" py "|" ww "|" wh "|" aj, n := this.sAw * 4 * sh
        if (!todo && k == this.kPrev && DllCall("ntdll\RtlCompareMemory", "ptr", this.sbits, "ptr", this.prev, "uptr", n, "uptr") = n)
            return (this.reg := px "|" py "|" ww "|" wh "|" aj, false)
        DllCall("RtlMoveMemory", "ptr", this.prev, "ptr", this.sbits, "uptr", n), this.kPrev := k
        this.Desenfoca(sw, sh, Round(Tema.escarcha / 100 * 24))
        ; agranda lo chico sobre el fondo, con saturación y tinte
        mw := this.mon[3], mh := this.mon[4]
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", mw, "int", mh, "int", mw * 4, "int", 0xE200B, "ptr", this.hbits, "ptr*", &dst := 0)
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", dst, "ptr*", &g := 0)
        DllCall("gdiplus\GdipSetInterpolationMode", "ptr", g, "int", 7), DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", g, "int", 4)
        DllCall("gdiplus\GdipSetCompositingMode", "ptr", g, "int", 1)
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", sw, "int", sh, "int", this.sAw * 4, "int", 0x22009, "ptr", this.sbits, "ptr*", &src := 0)
        at := this.Matriz()
        dx := x0 - mx, dy := y0 - my
        DllCall("gdiplus\GdipDrawImageRectRect", "ptr", g, "ptr", src, "float", dx, "float", dy, "float", rw, "float", rh
            , "float", 0, "float", 0, "float", sw, "float", sh, "int", 2, "ptr", at, "ptr", 0, "ptr", 0)
        DllCall("gdiplus\GdipSetCompositingMode", "ptr", g, "int", 0)
        d := Tema.P.oscuro, sx := rw / sw, sy := rh / sh     ; píxeles de pantalla por píxel chico
        ; refracción: en los bordes se ve lo que hay un poco más afuera, como a través de un vidrio grueso
        if (!todo && Tema.refraccion > 0 && !(Tema.refMax && DllCall("IsZoomed", "ptr", App.hwnd))) {
            b := Round((5 + Tema.refraccion / 100 * 17) * Gfx.esc), e := 1 + Tema.refraccion / 100 * 2.5, wx := px - x0, wy := py - y0
            DllCall("gdiplus\GdipSetCompositingMode", "ptr", g, "int", 1)
            for q in [[wx, wy, b, wh, wx - b * (e - 1), wy, b * e, wh], [wx + ww - b, wy, b, wh, wx + ww - b, wy, b * e, wh]
                , [wx, wy, ww, b, wx, wy - b * (e - 1), ww, b * e], [wx, wy + wh - b, ww, b, wx, wy + wh - b, ww, b * e]]
                DllCall("gdiplus\GdipDrawImageRectRect", "ptr", g, "ptr", src, "float", q[1] + dx, "float", q[2] + dy, "float", q[3], "float", q[4]
                    , "float", q[5] / sx, "float", q[6] / sy, "float", q[7] / sx, "float", q[8] / sy, "int", 2, "ptr", at, "ptr", 0, "ptr", 0)
            DllCall("gdiplus\GdipSetCompositingMode", "ptr", g, "int", 0)
            a := Round(Tema.refraccion / 100 * (d ? 70 : 110)) << 24 | 0xFFFFFF
            for q in [[wx, wy, b, wh, 0, a, 0], [wx + ww - b, wy, b, wh, 0, 0, a], [wx, wy, ww, b, 1, a, 0], [wx, wy + wh - b, ww, b, 1, 0, a]] {
                DllCall("gdiplus\GdipCreateLineBrushFromRect", "ptr", Gfx.RectF(q[1] + dx - 1, q[2] + dy - 1, q[3] + 2, q[4] + 2), "uint", q[6], "uint", q[7], "int", q[5], "int", 0, "ptr*", &br := 0)
                DllCall("gdiplus\GdipFillRectangle", "ptr", g, "ptr", br, "float", q[1] + dx, "float", q[2] + dy, "float", q[3], "float", q[4])
                DllCall("gdiplus\GdipDeleteBrush", "ptr", br)
            }
        }
        DllCall("gdiplus\GdipDisposeImageAttributes", "ptr", at), DllCall("gdiplus\GdipDisposeImage", "ptr", src)
        DllCall("gdiplus\GdipFlush", "ptr", g, "int", 1), DllCall("gdiplus\GdipDeleteGraphics", "ptr", g), DllCall("gdiplus\GdipDisposeImage", "ptr", dst)
        DllCall("GdiFlush")
        this.reg := px "|" py "|" ww "|" wh "|" aj
        return true
    }
    ; Desenfoque parejo con GDI puro (anda igual en cualquier equipo): cada pasada promedia
    ; la imagen con una copia corrida 1, 2, 4, 8… píxeles, para un lado y para el otro.
    ; Juntas dan una campana suave, sin cuadraditos.
    static Desenfoca(w, h, r) {
        a := this.sdc, c := this.tdc, s := 1
        while (s <= r && s < w && s < h) {
            for q in [[0, 0, s, 0], [s, 0, 0, 0], [0, 0, 0, s], [0, s, 0, 0]] {      ; derecha, izquierda, abajo, arriba
                hz := A_Index <= 2
                DllCall("BitBlt", "ptr", c, "int", 0, "int", 0, "int", w, "int", h, "ptr", a, "int", 0, "int", 0, "uint", 0xCC0020)
                DllCall("gdi32\GdiAlphaBlend", "ptr", a, "int", q[1], "int", q[2], "int", w - (hz ? s : 0), "int", h - (hz ? 0 : s)
                    , "ptr", c, "int", q[3], "int", q[4], "int", w - (hz ? s : 0), "int", h - (hz ? 0 : s), "uint", 0x800000)
            }
            s *= 2
        }
        DllCall("GdiFlush")
    }
    ; saturación y tinte en una sola matriz de color: sale = k · (saturado) + (1 − k) · tono
    static Matriz() {
        s := Tema.saturacion / 100 * 2, d := Tema.P.oscuro
        k := 1 - Tema.tinte / 100 * (d ? 0.85 : 0.9)
        tn := d ? (Tema.tono = "Grafito" ? 0x202226 : 0x1C1C1C) : 0xF3F3F3
        T := [(tn >> 16 & 255) / 255, (tn >> 8 & 255) / 255, (tn & 255) / 255], L := [0.2126, 0.7152, 0.0722]
        m := Buffer(100, 0)
        loop 3 {
            i := A_Index
            loop 3
                NumPut("float", k * ((1 - s) * L[i] + (A_Index = i ? s : 0)), m, ((i - 1) * 5 + A_Index - 1) * 4)
        }
        loop 3
            NumPut("float", (1 - k) * T[A_Index], m, (20 + A_Index - 1) * 4)
        NumPut("float", 1, m, 23 * 4)                       ; opaco siempre
        DllCall("gdiplus\GdipCreateImageAttributes", "ptr*", &a := 0)
        DllCall("gdiplus\GdipSetImageAttributesWrapMode", "ptr", a, "int", 3, "uint", 0, "int", 0)
        DllCall("gdiplus\GdipSetImageAttributesColorMatrix", "ptr", a, "int", 0, "int", 1, "ptr", m, "ptr", 0, "int", 0)
        return a
    }

}

; ══════════════════════════ CAMPO DE TEXTO ════════════════════════════
class Ed {
    __New(t := "", calc := false) {
        this.t := t, this.c := StrLen(t), this.a := this.c, this.calc := calc
        this.des := 0, this.ox := 0, this.tam := 15, this.f := "n", this.undo := []
    }
    Pon(t) {
        this.Guarda()
        this.t := t, this.c := this.a := StrLen(t)
    }
    Guarda() {
        if (!this.undo.Length || this.undo[-1] !== this.t)
            this.undo.Push(this.t)
        if (this.undo.Length > 60)
            this.undo.RemoveAt(1)
    }
    Deshace() {
        while this.undo.Length {
            t := this.undo.Pop()
            if (t !== this.t) {
                this.t := t, this.c := this.a := StrLen(t)
                return
            }
        }
    }
    Sel => SubStr(this.t, Min(this.a, this.c) + 1, Abs(this.a - this.c))
    Izq => SubStr(this.t, 1, this.c)
    Quita() {
        if (this.a = this.c)
            return false
        i := Min(this.a, this.c), f := Max(this.a, this.c)
        this.t := SubStr(this.t, 1, i) SubStr(this.t, f + 1), this.c := this.a := i
        return true
    }
    Mete(s) {
        this.Guarda(), this.Quita()
        this.t := SubStr(this.t, 1, this.c) s SubStr(this.t, this.c + 1)
        this.c += StrLen(s), this.a := this.c
    }
    ; largo de la "pieza" a la izquierda: "sen(" o " mod " se borran enteras
    Pieza() {
        if (this.calc && RegExMatch(this.Izq, "i)(?: (?:mod|nCr|nPr|AND|NAND|XOR|OR|NOR|ROL|ROR|<<|>>) |NOT |[a-zí]{2,}2?\(|[√∛]\(|Ans|⁻¹|.)$", &m))
            return m.Len
        return this.c > 0 ? 1 : 0
    }
    Atras() {
        this.Guarda()
        if !this.Quita() {
            n := this.Pieza()
            this.t := SubStr(this.t, 1, this.c - n) SubStr(this.t, this.c + 1), this.c -= n, this.a := this.c
        }
    }
    Supr() {
        this.Guarda()
        if !this.Quita()
            this.t := SubStr(this.t, 1, this.c) SubStr(this.t, this.c + 2)
    }
    Mueve(p, may) {
        this.c := Max(0, Min(StrLen(this.t), p))
        if !may
            this.a := this.c
    }
    PosDe(x) {                                              ; índice del texto bajo el mouse
        x -= this.ox, prev := 0
        loop StrLen(this.t) {
            w := Gfx.MideC(SubStr(this.t, 1, A_Index), this.tam, this.f)
            if (x < (prev + w) / 2)
                return A_Index - 1
            prev := w
        }
        return StrLen(this.t)
    }
    Dibuja(x, y, w, h, tam, f, col, der, foco) {
        P := Tema.P
        this.tam := tam, this.f := f
        tot := Gfx.MideC(this.t, tam, f), xc := Gfx.MideC(this.Izq, tam, f)
        if (tot <= w - 2)
            ox := der ? x + w - tot - 2 : x
        else {
            this.des := Max(xc - w + 4, Min(this.des, xc))
            this.des := Max(0, Min(this.des, tot - w + 4)), ox := x - this.des
        }
        this.ox := ox
        App.Clip(x - 1, y, w + 2, h)
        if (foco && this.a != this.c) {
            xa := Gfx.MideC(SubStr(this.t, 1, this.a), tam, f)
            Gfx.Caja(ox + Min(xa, xc), y + h / 2 - tam * 0.7, Abs(xa - xc), tam * 1.4, 3, P.acSel)
        }
        Gfx.TextoC(this.t, ox, y, tot + 20, h, tam, col, 0, f)
        if (foco && App.parpadeo && this.a = this.c)
            Gfx.Linea(ox + xc + 0.5, y + h / 2 - tam * 0.62, ox + xc + 0.5, y + h / 2 + tam * 0.62, P.acento, 1.5)
        App.ClipFin()
    }
}

; ══════════════════════════ CONVERSOR DE UNIDADES ═════════════════════
class Unidades {
    ; cada unidad: [nombre, símbolo, cuántas unidades base vale]
    static cat := ["Longitud", "Masa", "Temperatura", "Superficie", "Volumen", "Velocidad", "Tiempo", "Datos", "Energía", "Potencia", "Presión", "Ángulo", "Consumo", "Fuerza", "Torque", "Caudal", "Densidad", "Frecuencia"]
    static u := Map(
        "Longitud", [["Milímetro", "mm", 0.001], ["Centímetro", "cm", 0.01], ["Metro", "m", 1], ["Kilómetro", "km", 1000], ["Pulgada", "in", 0.0254], ["Pie", "ft", 0.3048], ["Yarda", "yd", 0.9144], ["Milla", "mi", 1609.344], ["Milla náutica", "nmi", 1852], ["Micrómetro", "µm", 1e-6], ["Nanómetro", "nm", 1e-9], ["Año luz", "ly", 9460730472580800]],
        "Masa", [["Miligramo", "mg", 1e-6], ["Gramo", "g", 0.001], ["Kilogramo", "kg", 1], ["Tonelada", "t", 1000], ["Onza", "oz", 0.028349523125], ["Libra", "lb", 0.45359237], ["Quintal métrico", "q", 100], ["Stone", "st", 6.35029318], ["Quilate", "ct", 0.0002]],
        "Temperatura", [["Celsius", "°C", 0], ["Fahrenheit", "°F", 0], ["Kelvin", "K", 0]],
        "Superficie", [["Centímetro²", "cm²", 0.0001], ["Metro²", "m²", 1], ["Hectárea", "ha", 10000], ["Kilómetro²", "km²", 1000000], ["Pulgada²", "in²", 0.00064516], ["Pie²", "ft²", 0.09290304], ["Acre", "ac", 4046.8564224], ["Milla²", "mi²", 2589988.110336]],
        "Volumen", [["Mililitro", "ml", 0.001], ["Litro", "l", 1], ["Metro cúbico", "m³", 1000], ["Centímetro cúbico", "cm³", 0.001], ["Cucharadita", "tsp", 0.00492892159375], ["Cucharada", "tbsp", 0.01478676478125], ["Taza (EE. UU.)", "cup", 0.2365882365], ["Onza líquida", "fl oz", 0.0295735295625], ["Pinta (EE. UU.)", "pt", 0.473176473], ["Galón (EE. UU.)", "gal", 3.785411784], ["Pie cúbico", "ft³", 28.316846592]],
        "Velocidad", [["Metro/segundo", "m/s", 1], ["Kilómetro/hora", "km/h", 1 / 3.6], ["Milla/hora", "mph", 0.44704], ["Nudo", "kn", 1852 / 3600], ["Pie/segundo", "ft/s", 0.3048], ["Mach (20 °C)", "Ma", 343.2]],
        "Tiempo", [["Milisegundo", "ms", 0.001], ["Segundo", "s", 1], ["Minuto", "min", 60], ["Hora", "h", 3600], ["Día", "d", 86400], ["Semana", "sem", 604800], ["Mes (30,44 días)", "mes", 2629746], ["Año (365,24 días)", "año", 31556952]],
        "Datos", [["Bit", "b", 0.125], ["Byte", "B", 1], ["Kilobyte", "KB", 1000], ["Megabyte", "MB", 1000000], ["Gigabyte", "GB", 1000000000], ["Terabyte", "TB", 1000000000000], ["Kibibyte", "KiB", 1024], ["Mebibyte", "MiB", 1048576], ["Gibibyte", "GiB", 1073741824], ["Tebibyte", "TiB", 1099511627776], ["Megabit", "Mb", 125000], ["Gigabit", "Gb", 125000000]],
        "Energía", [["Joule", "J", 1], ["Kilojoule", "kJ", 1000], ["Caloría", "cal", 4.184], ["Kilocaloría", "kcal", 4184], ["Watt-hora", "Wh", 3600], ["Kilowatt-hora", "kWh", 3600000], ["BTU", "BTU", 1055.05585262], ["Electronvoltio", "eV", 1.602176634e-19]],
        "Potencia", [["Watt", "W", 1], ["Kilowatt", "kW", 1000], ["Megawatt", "MW", 1000000], ["Caballo de vapor", "CV", 735.49875], ["Horsepower", "hp", 745.6998715822702], ["BTU/hora", "BTU/h", 1055.05585262 / 3600], ["Frigoría/hora", "fg/h", 4184 / 3600]],
        "Presión", [["Pascal", "Pa", 1], ["Hectopascal", "hPa", 100], ["Kilopascal", "kPa", 1000], ["Bar", "bar", 100000], ["Atmósfera", "atm", 101325], ["PSI", "psi", 6894.757293168], ["mm de mercurio", "mmHg", 133.322387415], ["kgf/cm²", "kg/cm²", 98066.5]],
        "Ángulo", [["Grado", "°", 1], ["Radián", "rad", 57.29577951308232], ["Gradián", "gon", 0.9], ["Minuto de arco", "′", 1 / 60], ["Segundo de arco", "″", 1 / 3600], ["Vuelta", "rev", 360]],
        "Consumo", [["Litros/100 km", "l/100 km", 0], ["Kilómetros/litro", "km/l", 0], ["Millas/galón (EE. UU.)", "mpg", 0]],
        "Fuerza", [["Newton", "N", 1], ["Kilonewton", "kN", 1000], ["Kilogramo-fuerza", "kgf", 9.80665], ["Libra-fuerza", "lbf", 4.4482216152605], ["Dina", "dyn", 1e-5]],
        "Torque", [["Newton metro", "N·m", 1], ["Kilogramo-fuerza metro", "kgf·m", 9.80665], ["Libra-pie", "lbf·ft", 1.3558179483314], ["Libra-pulgada", "lbf·in", 0.1129848290276]],
        "Caudal", [["Litro/segundo", "l/s", 1], ["Litro/minuto", "l/min", 1 / 60], ["Litro/hora", "l/h", 1 / 3600], ["Metro cúbico/hora", "m³/h", 1000 / 3600], ["Galón/minuto (EE. UU.)", "gpm", 3.785411784 / 60]],
        "Densidad", [["Kilogramo/metro cúbico", "kg/m³", 1], ["Gramo/centímetro cúbico", "g/cm³", 1000], ["Gramo/litro", "g/l", 1], ["Libra/pie cúbico", "lb/ft³", 16.01846337396]],
        "Frecuencia", [["Hertz", "Hz", 1], ["Kilohertz", "kHz", 1000], ["Megahertz", "MHz", 1000000], ["Gigahertz", "GHz", 1000000000], ["Vueltas/minuto", "rpm", 1 / 60]])

    static Conv(cat, v, de, a) {
        if (de = a)
            return v
        if (cat = "Temperatura") {
            c := de = 1 ? v : de = 2 ? (v - 32) * 5 / 9 : v - 273.15
            if (c < -273.1500001)
                Motor.Falla("Por debajo del cero absoluto")
            return a = 1 ? c : a = 2 ? c * 9 / 5 + 32 : c + 273.15
        }
        if (cat = "Consumo") {
            if (v <= 0)
                Motor.Falla("Ingresá un valor mayor que cero")
            kml := de = 1 ? 100 / v : de = 2 ? v : v * 1.609344 / 3.785411784
            return a = 1 ? 100 / kml : a = 2 ? kml : kml * 3.785411784 / 1.609344
        }
        return v * this.u[cat][de][3] / this.u[cat][a][3]
    }
}

; ══════════════════════════ COTIZACIONES ══════════════════════════════
; Se conecta al entrar en Monedas (se puede desactivar en Ajustes) o al tocar «Actualizar». La última consulta queda guardada.
class Moneda {
    static nom := ["Peso argentino", "Dólar (referencia)", "Dólar oficial", "Dólar blue", "Dólar MEP", "Dólar CCL", "Dólar tarjeta", "Dólar cripto", "Euro", "Real", "Peso uruguayo", "Peso chileno", "Guaraní", "Boliviano", "Sol peruano", "Peso colombiano", "Peso mexicano", "Libra esterlina", "Franco suizo", "Dólar canadiense", "Dólar australiano", "Yen", "Yuan"]
    static cod := ["ARS", "USD", "oficial", "blue", "bolsa", "contadoconliqui", "tarjeta", "cripto", "EUR", "BRL", "UYU", "CLP", "PYG", "BOB", "PEN", "COP", "MXN", "GBP", "CHF", "CAD", "AUD", "JPY", "CNY"]
    static cuando := "", sola := true, de := 4, a := 1
    static q := Map(), fecha := "", estado := "", ped := [], t0 := 0
    static Trae() {
        if this.ped.Length
            return
        this.estado := "Consultando…", App.azarN++, this.ped := []
        for u in ["https://dolarapi.com/v1/dolares", "https://open.er-api.com/v6/latest/USD", "https://api.bluelytics.com.ar/v2/latest"] {
            q := {h: 0, t: "", s: 0, listo: false}
            try q.h := ComObject("WinHttp.WinHttpRequest.5.1"), q.h.Open("GET", u, true), q.h.SetRequestHeader("User-Agent", "CalculadoraModerna"), q.h.Send()
            catch
                q.listo := true
            this.ped.Push(q)
        }
        this.t0 := A_TickCount, SetTimer(this.rev := ObjBindMethod(this, "Revisa"), 200), App.Refresca()
    }
    static Revisa() {                                       ; espera sin trabar la ventana; cada servicio falla por separado
        faltan := 0, tarde := A_TickCount - this.t0 > 12000
        for q in this.ped {
            if q.listo
                continue
            try {
                fin := q.h.WaitForResponse(0)
                if !fin
                    try fin := q.h.Status > 0               ; según la versión de Windows avisa de una forma u otra
                if fin {
                    q.listo := true, q.s := q.h.Status
                    if (q.s = 200)
                        q.t := q.h.ResponseText
                } else
                    faltan++
            } catch
                q.listo := true
        }
        if (faltan && !tarde)
            return
        ok := this.Carga(this.ped[1].t, this.ped[2].t, this.ped[3].t), dol := this.nuevoDolar, s := this.ped[1].s
        if ok
            this.fecha := FormatTime(, "dd/MM/yyyy HH:mm"), this.cuando := A_Now, this.Guarda()
        this.Fin(!ok ? "No se pudo conectar. Revisá internet y tocá «Actualizar»" : dol ? "" : "No llegaron los valores del dólar" (s && s != 200 ? " (error " s ")" : "") ". Se usa el valor de referencia")
    }
    static Fin(t) {
        if this.HasOwnProp("rev")
            SetTimer(this.rev, 0)
        this.ped := [], this.estado := t, App.azarN++, App.Refresca()
    }
    static nuevoDolar := false
    static Dato(o, k) {                                     ; un número del objeto, en cualquier orden y con o sin espacios
        return RegExMatch(o, '"' k '"\s*:\s*"?(\d+(?:\.\d+)?)', &m) ? Float(InStr(m[1], ".") ? m[1] : m[1] ".0") : 0
    }
    static Carga(a, b, c := "") {
        n := Map(), p := 1
        while RegExMatch(a, "\{[^{}]*\}", &m, p) {
            p := m.Pos + m.Len
            if RegExMatch(m[0], '"casa"\s*:\s*"(\w+)"', &q) {
                co := this.Dato(m[0], "compra"), ve := this.Dato(m[0], "venta")
                if (co || ve)
                    n[q[1]] := [co ? co : ve, ve ? ve : co]
            }
        }
        for k in ["oficial", "blue"]                        ; segunda fuente, si la primera no contestó
            if (!n.Has(k) && RegExMatch(c, '"' k '"\s*:\s*(\{[^{}]*\})', &m)) {
                co := this.Dato(m[1], "value_buy"), ve := this.Dato(m[1], "value_sell")
                if (co && ve)
                    n[k] := [co, ve]
            }
        this.nuevoDolar := n.Count > 0
        for k in this.cod
            if (StrLen(k) = 3 && (v := this.Dato(b, k)))
                n[k] := v
        if !(n.Has("ARS") || n.Has("oficial"))
            return false
        for k, z in this.q                                  ; lo que no llegó conserva el último valor conocido
            if !n.Has(k)
                n[k] := z
        this.q := n
        return true
    }
    static Lugar(k, d) {
        for z in this.cod
            if (z = k)
                return A_Index
        return d
    }
    static Entra() {                                        ; al abrir la sección, actualiza si pasó más de media hora
        if (this.sola && !this.ped.Length && (this.cuando = "" || DateDiff(A_Now, this.cuando, "Minutes") >= 30))
            this.Trae()
    }
    static Conv(v, i, j) => i = j ? v : v * this.EnPesos(this.cod[i], 1) / this.EnPesos(this.cod[j], 2)
    static EnPesos(k, lado) {                               ; lado: 1 compra, 2 venta (solo dólares)
        if (k = "ARS")
            return 1
        if (!this.q.Has(k) || !(this.q[k] is Array) && !this.q.Has("ARS"))
            Motor.Falla("No hay cotización para esa moneda")
        z := this.q[k]
        return z is Array ? z[lado] : this.q["ARS"] / z
    }
    static Guarda() {
        t := this.fecha
        for k, z in this.q
            t .= "`n" k "|" (z is Array ? z[1] "|" z[2] : z)
        try {
            DirCreate(App.dir)
            f := FileOpen(App.dir "\cotizaciones.txt", "w", "UTF-8"), f.Write(t), f.Close()
        }
    }
    static Lee() {
        try {
            loop parse FileRead(App.dir "\cotizaciones.txt", "UTF-8"), "`n", "`r" {
                z := StrSplit(A_LoopField, "|")
                if (A_Index = 1)
                    this.fecha := A_LoopField
                else if (z.Length > 1)
                    this.q[z[1]] := z.Length = 3 ? [Float(z[2]), Float(z[3])] : Float(z[2])
            }
        }
    }
}

; ══════════════════════════ HERRAMIENTAS ══════════════════════════════
; Cada pestaña: nombre, campos [clave, etiqueta, valor inicial, (opciones)] y función.
; Para agregar una herramienta nueva alcanza con sumar una línea acá y su función abajo.
class Calculos {
    static hoy := FormatTime(, "dd/MM/yyyy")
    static def := Map(
        "ecu", [
            {n: "Cuadrática", ay: "a·x² + b·x + c = 0", c: [["a", "a", "1"], ["b", "b", "-3"], ["c", "c", "2"]], f: "Cuad"},
            {n: "Lineal", ay: "a·x + b = c", c: [["a", "a", "2"], ["b", "b", "3"], ["c", "c", "11"]], f: "Lineal"},
            {n: "Cúbica", ay: "a·x³ + b·x² + c·x + d = 0", c: [["a", "a", "1"], ["b", "b", "-6"], ["c", "c", "11"], ["d", "d", "-6"]], f: "Cubica"},
            {n: "Sistema 2×2", ay: "a·x + b·y = c   ·   d·x + e·y = f", c: [["a", "a", "2"], ["b", "b", "1"], ["c", "c", "7"], ["d", "d", "1"], ["e", "e", "-1"], ["f", "f", "-1"]], f: "Sis2"},
            {n: "Sistema 3×3", ay: "Cada fila: coeficientes de x, y, z y el término independiente", c: [["r1", "Ecuación 1", "2 1 -1 8"], ["r2", "Ecuación 2", "-3 -1 2 -11"], ["r3", "Ecuación 3", "-2 1 2 -3"]], f: "Sis3"},
            {n: "Cualquier f(x)", ay: "Busca los valores de x donde f(x) = 0 (ángulos en radianes)", c: [["f", "f(x)", "x^3 - 2x - 5"], ["d", "Desde", "-10"], ["h", "Hasta", "10"]], f: "Raices"},
            {n: "Derivada e integral", ay: "Derivada en un punto y área entre «Desde» y «Hasta» (en radianes)", c: [["f", "f(x)", "x^2"], ["x", "Derivar en x =", "3"], ["d", "Desde", "0"], ["h", "Hasta", "3"]], f: "DerInt"},
            {n: "Tabla de valores", ay: "Los valores de f(x) entre dos puntos (en radianes)", c: [["f", "f(x)", "x^2 - 4"], ["d", "Desde", "-5"], ["h", "Hasta", "5"], ["p", "Paso", "1"]], f: "Tabla"}],
        "geo", [
            {n: "Círculo", ay: "Con el radio salen todas las demás medidas", c: [["r", "Radio", "5"]], f: "Circulo"},
            {n: "Rectángulo", ay: "Área, perímetro y diagonal", c: [["b", "Base", "8"], ["a", "Altura", "5"]], f: "Rectang"},
            {n: "Triángulo", ay: "A partir de los tres lados", c: [["a", "Lado a", "3"], ["b", "Lado b", "4"], ["c", "Lado c", "5"]], f: "Triang"},
            {n: "Pitágoras", ay: "Completá dos lados y dejá vacío el que querés calcular", c: [["a", "Cateto a", "3"], ["b", "Cateto b", "4"], ["c", "Hipotenusa", ""]], f: "Pitag"},
            {n: "Polígono regular", ay: "Todos los lados iguales", c: [["n", "Cantidad de lados", "6"], ["l", "Lado", "4"]], f: "Polig"},
            {n: "Caja", ay: "Medidas en centímetros para ver también los litros", c: [["l", "Largo", "50"], ["a", "Ancho", "30"], ["h", "Alto", "20"]], f: "Caja3"},
            {n: "Cilindro, cono y esfera", ay: "La esfera usa solo el radio", c: [["r", "Radio", "3"], ["h", "Altura", "10"]], f: "Redondos"}],
        "fis", [
            {n: "Ley de Ohm", ay: "Completá dos valores y dejá vacíos los otros dos", c: [["v", "Tensión (V)", "220"], ["i", "Corriente (A)", ""], ["r", "Resistencia (Ω)", ""], ["p", "Potencia (W)", "1500"]], f: "Ohm"},
            {n: "Consumo eléctrico", ay: "Cuánto gasta un aparato", c: [["w", "Potencia (W)", "1500"], ["h", "Horas por día", "4"], ["d", "Días", "30"], ["p", "Precio del kWh", "150"]], f: "Luz"},
            {n: "Combustible", ay: "Costo de un viaje", c: [["k", "Distancia (km)", "400"], ["l", "Consumo (l/100 km)", "8"], ["p", "Precio por litro", "1500"], ["n", "Personas", "1"]], f: "Nafta"},
            {n: "Movimiento", ay: "Aceleración constante, en metros y segundos", c: [["v", "Velocidad inicial", "0"], ["a", "Aceleración", "9,8"], ["t", "Tiempo", "3"]], f: "Movim"},
            {n: "Velocidad media", ay: "Tiempo como 1:30 (horas y minutos)", c: [["d", "Distancia (km)", "150"], ["t", "Tiempo (h:mm)", "1:45"]], f: "VelMed"}],
        "info", [
            {n: "Colores", ay: "Escribí #60CDFF o 96, 205, 255", c: [["c", "Color", "#60CDFF"]], f: "Color"},
            {n: "Texto", ay: "Cuenta letras y palabras y lo pasa a otros códigos", c: [["t", "Texto", "Hola mundo"]], f: "Texto", ancho: 1},
            {n: "Red IPv4", ay: "Dirección con máscara, como 192.168.1.10/24", c: [["i", "Dirección", "192.168.1.10/24"]], f: "Red"},
            {n: "Descarga", ay: "Cuánto tarda en bajar un archivo", c: [["t", "Tamaño", "4,7"], ["u", "Unidad", 2, ["MB", "GB", "TB"]], ["v", "Velocidad (Mbps)", "100"]], f: "Descarga"},
            {n: "Fecha Unix", ay: "Un número de segundos, o una fecha como 31/12/2026 18:30", c: [["f", "Valor", "1800000000"]], f: "Unix"}],
        "mat", [
            {n: "Operaciones", ay: "Separá los números con espacio y las filas con punto y coma", c: [["A", "Matriz A", "1 2; 3 4"], ["B", "Matriz B", "0 1; 1 0"], ["o", "Operación", 3, ["A + B", "A − B", "A × B", "B × A"]]], f: "MatOp"},
            {n: "Una matriz", ay: "Determinante, rango, traza, transpuesta e inversa", c: [["A", "Matriz A", "2 1 1; 1 3 2; 1 0 0"]], f: "MatUna"},
            {n: "Vectores", ay: "Dos vectores con la misma cantidad de componentes", c: [["A", "Vector u", "1 2 3"], ["B", "Vector v", "4 5 6"]], f: "Vect"}],
        "est", [
            {n: "Resumen de datos", ay: "Separá los números con espacio o punto y coma", c: [["d", "Datos", "12 15 11 18 15 20 9 14"]], f: "Resumen", ancho: 1},
            {n: "Regresión lineal", ay: "Misma cantidad de valores en X y en Y", c: [["x", "Valores X", "1 2 3 4 5"], ["y", "Valores Y", "2,1 3,9 6,2 7,8 10,1"]], f: "Regresion"},
            {n: "Normal", ay: "Distribución normal: probabilidad de un valor", c: [["m", "Media", "100"], ["s", "Desvío", "15"], ["x", "Valor x", "120"]], f: "Normal"},
            {n: "Binomial", ay: "Probabilidad de k éxitos en n intentos", c: [["n", "Intentos n", "10"], ["p", "Probabilidad (%)", "50"], ["k", "Éxitos k", "4"]], f: "Binomial"}],
        "fin", [
            {n: "IVA", ay: "Agrega o descuenta el IVA de un importe", c: [["i", "Importe", "10000"], ["a", "Alícuota (%)", "21"], ["t", "El importe es", 1, ["Neto (sin IVA)", "Final (con IVA)"]]], f: "Iva"},
            {n: "Porcentajes", ay: "Todas las cuentas de porcentaje entre A y B", c: [["a", "A", "25"], ["b", "B", "200"]], f: "Porc"},
            {n: "Descuento", ay: "Podés encadenar descuentos: 20 + 10", c: [["p", "Precio", "50000"], ["d", "Descuento (%)", "20"], ["e", "Descuento extra (%)", "0"]], f: "Desc"},
            {n: "Préstamo", ay: "Sistema francés, cuota fija", c: [["m", "Monto", "1000000"], ["t", "Tasa anual TNA (%)", "60"], ["n", "Cuotas (meses)", "12"]], f: "Prestamo"},
            {n: "Interés compuesto", ay: "Con aporte mensual opcional", c: [["c", "Capital inicial", "100000"], ["t", "Tasa anual TNA (%)", "35"], ["n", "Meses", "12"], ["a", "Aporte mensual", "0"]], f: "Interes"},
            {n: "Margen", ay: "Costo, precio de venta y ganancia", c: [["c", "Costo", "800"], ["v", "Precio de venta", "1200"]], f: "Margen"},
            {n: "Dividir cuenta", ay: "Propina y total por persona", c: [["t", "Total", "48000"], ["p", "Propina (%)", "10"], ["n", "Personas", "4"]], f: "Propina"},
            {n: "Plazo fijo", ay: "Interés simple a una cantidad de días", c: [["c", "Capital", "1000000"], ["t", "Tasa anual TNA (%)", "30"], ["d", "Días", "30"]], f: "Plazo"},
            {n: "Contado o cuotas", ay: "Compara pagar todo hoy con pagar en cuotas fijas, según la inflación", c: [["p", "Precio de contado", "100000"], ["c", "Valor de cada cuota", "11000"], ["n", "Cantidad de cuotas", "12"], ["i", "Inflación mensual (%)", "2"]], f: "Cuotas"},
            {n: "Inflación", ay: "Cuánto vale un importe después de varios meses", c: [["m", "Importe", "100000"], ["i", "Inflación mensual (%)", "2"], ["n", "Meses", "12"]], f: "Inflacion"},
            {n: "Qué conviene", ay: "Compara el precio por unidad de dos productos", c: [["a", "Precio A", "2500"], ["ca", "Cantidad A", "900"], ["b", "Precio B", "4100"], ["cb", "Cantidad B", "1500"]], f: "Conviene"},
            {n: "Aumento", ay: "Cuánto cambió un sueldo o un precio", c: [["a", "Antes", "500000"], ["b", "Después", "580000"], ["i", "Inflación del período (%)", "10"]], f: "Aumento"}],
        "fecha", [
            {n: "Diferencia", ay: "Fechas como día/mes/año", c: [["a", "Desde", "@hoy"], ["b", "Hasta", "31/12/" (A_YYYY + 0)]], f: "FDif"},
            {n: "Sumar o restar", ay: "Usá números negativos para restar", c: [["a", "Fecha", "@hoy"], ["d", "Días", "30"], ["m", "Meses", "0"], ["y", "Años", "0"]], f: "FSum"},
            {n: "Edad", ay: "Edad exacta y próximo cumpleaños", c: [["a", "Fecha de nacimiento", "15/03/1995"]], f: "Edad"},
            {n: "Horas", ay: "Suma de horas como 8:30 7:45 -1:15", c: [["h", "Horas", "8:30 7:45 9:10"]], f: "Horas", ancho: 1}],
        "num", [
            {n: "Primos y divisores", ay: "Para números enteros positivos", c: [["n", "Número", "360"]], f: "Primos"},
            {n: "MCD y MCM", ay: "Dos o más enteros separados por espacio", c: [["n", "Números", "24 36 60"]], f: "McdM"},
            {n: "Fracciones", ay: "Convierte un decimal en fracción", c: [["n", "Decimal o cuenta", "0,375"]], f: "Fracc"},
            {n: "Romanos", ay: "Funciona en los dos sentidos, de 1 a 3999", c: [["n", "Número", "2026"]], f: "Romano"},
            {n: "En letras", ay: "Para cheques, recibos y contratos", c: [["n", "Importe", "1250430,50"], ["m", "Terminar en", 1, ["pesos con 50/100", "Solo el número"]]], f: "Letras"},
            {n: "Regla de tres", ay: "Si A es a B, entonces C es a…", c: [["a", "A", "3"], ["b", "B", "450"], ["c", "C", "7"], ["t", "Tipo", 1, ["Directa", "Inversa"]]], f: "Tres"},
            {n: "Bases", ay: "Convierte un entero entre bases de 2 a 36", c: [["n", "Número", "FF"], ["d", "Base de origen", "16"], ["a", "Base de destino", "2"]], f: "Bases"},
            {n: "Combinatoria", ay: "Formas de elegir r elementos entre n", c: [["n", "Total n", "10"], ["r", "Elegidos r", "3"]], f: "Combi"},
            {n: "Sucesiones", ay: "Términos y suma de una sucesión", c: [["t", "Tipo", 1, ["Aritmética (se suma)", "Geométrica (se multiplica)", "Fibonacci"]], ["a", "Primer término", "2"], ["r", "Razón", "3"], ["n", "Cantidad de términos", "10"]], f: "Suces"},
            {n: "Azar", ay: "Cambiá cualquier dato o tocá «Generar» para otra tirada", c: [["a", "Desde", "1"], ["b", "Hasta", "45"], ["n", "Cantidad", "6"], ["r", "Repetidos", 1, ["Sin repetir", "Con repetidos"]]], f: "Azar", boton: "Generar"}])

    static F(v, d := "") => Motor.Fmt(v, true, d)
    static N(v, k, n := "") => Motor.Val(v[k], n = "" ? k : n)
    static Ent(v, k, n, mn, mx) {
        q := this.N(v, k, n)
        if (q != Floor(q) || q < mn || q > mx)
            Motor.Falla(n ": un entero de " mn " a " this.F(mx))
        return Integer(q)
    }
    static Pl(v) => Abs(v - Round(v, 10)) < 1e-12 * Max(1, Abs(v)) ? Round(v, 10) + 0 : v   ; quita ruido

    static Sig(v) => (v is Integer) || v = 0 ? v : Float(Format("{:.13e}", v))
    static Cif(v) {                                         ; redondea a 7 cifras significativas
        if (v = 0 || Abs(v) > 1e15)
            return v
        return Round(v, 6 - Floor(Log(Abs(v)))) + 0
    }

    ; ── Ecuaciones ─────────────────────────────────────────────────────
    static Lineal(v) {
        a := this.N(v, "a"), b := this.N(v, "b"), c := this.N(v, "c")
        if (a = 0)
            return [["Resultado", b = c ? "Infinitas soluciones" : "Sin solución", 1]]
        return [["x", this.F(Motor.Div(Motor.Sum(c, -b), a)), 1]]
    }
    static Cuad(v) {
        a := this.N(v, "a"), b := this.N(v, "b"), c := this.N(v, "c")
        if (a = 0)
            Motor.Falla("Con a = 0 no es cuadrática")
        d := Motor.Sum(Motor.Mul(b, b), -Motor.Mul(4, Motor.Mul(a, c))), r := []
        if (d < 0) {
            re := this.F(this.Pl(-b / (2 * a))), im := this.F(this.Pl(Abs(Sqrt(-d) / (2 * a))))
            r.Push(["x₁", re " + " im "i", 1], ["x₂", re " - " im "i", 1], ["Tipo", "Raíces complejas"])
        } else {
            q := -(b + (b < 0 ? -1 : 1) * Sqrt(d)) / 2, x1 := q / a, x2 := q = 0 ? 0 : c / q
            r.Push(["x₁", this.F(this.Pl(Max(x1, x2))), 1], ["x₂", this.F(this.Pl(Min(x1, x2))), 1])
            r.Push(["Tipo", d = 0 ? "Raíz doble" : "Dos raíces reales"])
        }
        xv := -b / (2 * a)
        r.Push(["Discriminante", this.F(d)], ["Vértice", "(" this.F(this.Pl(xv)) "; " this.F(this.Pl(c - b * b / (4 * a))) ")"])
        return r
    }
    static Cubica(v) {
        a := this.N(v, "a"), b := this.N(v, "b") / a0(a), c := this.N(v, "c") / a, d := this.N(v, "d") / a
        a0(q) {
            if (q = 0)
                Motor.Falla("Con a = 0 no es cúbica")
            return q
        }
        q := (3 * c - b * b) / 9, r := (9 * b * c - 27 * d - 2 * b ** 3) / 54, D3 := q ** 3 + r * r
        if (Abs(D3) < 1e-12 * Max(1, r * r))
            D3 := 0
        cb(z) => z < 0 ? -((-z) ** (1 / 3)) : z = 0 ? 0 : z ** (1 / 3)
        if (D3 > 0) {
            s := cb(r + Sqrt(D3)), t := cb(r - Sqrt(D3))
            re := this.F(this.Pl(-b / 3 - (s + t) / 2)), im := this.F(this.Pl(Abs(Sqrt(3) * (s - t) / 2)))
            return [["x₁", this.F(this.Pl(s + t - b / 3)), 1], ["x₂", re " + " im "i", 1], ["x₃", re " - " im "i", 1], ["Tipo", "Una real y dos complejas"]]
        }
        if (q = 0 || r * r = 0 && q = 0)
            return [["x₁ = x₂ = x₃", this.F(this.Pl(-b / 3)), 1], ["Tipo", "Raíz triple"]]
        th := ACos(Max(-1, Min(1, r / Sqrt(-q ** 3)))), m := 2 * Sqrt(-q), xs := [], R3 := []
        loop 3
            xs.Push(this.Pl(m * Cos((th + 2 * Motor.PI * (A_Index - 1)) / 3) - b / 3))
        for z in this.Orden(xs)
            R3.Push(["x" SubStr("₁₂₃", A_Index, 1), this.F(this.Pl(z)), 1])
        R3.Push(["Tipo", D3 = 0 ? "Raíces reales, una repetida" : "Tres raíces reales"])
        return R3
    }
    static Sis2(v) {
        a := this.N(v, "a"), b := this.N(v, "b"), c := this.N(v, "c"), d := this.N(v, "d"), e := this.N(v, "e"), f := this.N(v, "f")
        dt := Motor.Sum(Motor.Mul(a, e), -Motor.Mul(b, d))
        dx := Motor.Sum(Motor.Mul(c, e), -Motor.Mul(b, f)), dy := Motor.Sum(Motor.Mul(a, f), -Motor.Mul(c, d))
        if (dt = 0)
            return [["Resultado", dx = 0 && dy = 0 ? "Infinitas soluciones" : "Sin solución", 1], ["Determinante", "0"]]
        return [["x", this.F(Motor.Div(dx, dt)), 1], ["y", this.F(Motor.Div(dy, dt)), 1], ["Determinante", this.F(dt)]]
    }
    static Sis3(v) {
        m := []
        loop 3 {
            q := Motor.Lista(v["r" A_Index])
            if (q.Length != 4)
                Motor.Falla("La ecuación " A_Index " necesita 4 números")
            m.Push(q)
        }
        rk := this.Gauss(m, 3)
        for f in m
            if (this.Cero(f[1]) && this.Cero(f[2]) && this.Cero(f[3]) && !this.Cero(f[4]))
                return [["Resultado", "Sin solución", 1]]
        if (rk < 3)
            return [["Resultado", "Infinitas soluciones", 1]]
        return [["x", this.F(this.Pl(m[1][4])), 1], ["y", this.F(this.Pl(m[2][4])), 1], ["z", this.F(this.Pl(m[3][4])), 1]]
    }
    static Cero(q) => Abs(q) < 1e-11
    ; Gauss-Jordan en el lugar. Devuelve el rango; dt recibe el determinante.
    static Gauss(m, cols, &dt := 1) {
        fil := 1, dt := 1.0
        loop cols {
            c := A_Index, mj := 0
            if (fil > m.Length)
                break
            loop m.Length - fil + 1 {
                i := fil + A_Index - 1
                if (!this.Cero(m[i][c]) && (!mj || Abs(m[i][c]) > Abs(m[mj][c])))
                    mj := i
            }
            if !mj {
                dt := 0
                continue
            }
            if (mj != fil)
                t := m[mj], m[mj] := m[fil], m[fil] := t, dt := -dt
            pv := m[fil][c], dt *= pv
            loop m[fil].Length
                m[fil][A_Index] /= pv
            loop m.Length {
                i := A_Index
                if (i = fil || (k := m[i][c]) = 0)
                    continue
                loop m[i].Length
                    m[i][A_Index] -= k * m[fil][A_Index]
            }
            fil++
        }
        return fil - 1
    }
    static Raices(v) {
        nd := Motor.Parse(v["f"]), a := this.N(v, "d", "Desde"), b := this.N(v, "h", "Hasta")
        if (a >= b)
            Motor.Falla("«Desde» debe ser menor que «Hasta»")
        g := Motor.ang, Motor.ang := "RAD", r := [], n := 1200, pas := (b - a) / n
        fx(x) {
            try return Float(Motor.Ev(nd, x))
            return ""
        }
        px := a, py := fx(a)
        if (py = 0)
            r.Push(a)
        loop n {
            x := a + A_Index * pas, y := fx(x)
            if (y != "" && y = 0)
                r.Push(x)
            else if (y != "" && py != "" && py * y < 0) {
                lo := px, hi := x, ylo := py
                loop 70 {
                    md := (lo + hi) / 2, ym := fx(md)
                    if (ym = "" || ym = 0)
                        break
                    if (ylo * ym < 0)
                        hi := md
                    else
                        lo := md, ylo := ym
                }
                if (ym != "" && Abs(ym) <= Max(Abs(py), Abs(y)))      ; descarta asíntotas
                    r.Push(md)
            }
            px := x, py := y
        }
        Motor.ang := g, s := []
        if !r.Length
            return [["Resultado", "No encontré raíces en el intervalo", 1], ["Nota", "Si la curva solo toca el eje, probá verla en Gráficas"]]
        for q in r {
            if (A_Index > 40)
                break
            s.Push(["x" (r.Length > 1 ? " #" A_Index : ""), this.F(this.Pl(q)), r.Length < 5])
        }
        return s
    }

    static DerInt(v) {
        nd := Motor.Parse(v["f"]), x := this.N(v, "x", "Derivar en x"), a := this.N(v, "d", "Desde"), b := this.N(v, "h", "Hasta"), Motor.ang := "RAD"
        fx(q) => Float(Motor.Fin(Motor.Ev(nd, q)))
        r := []
        try {
            h := 0.001 * Max(1, Abs(x)), d1 := (fx(x + h) - fx(x - h)) / (2 * h), h /= 2, d2 := (fx(x + h) - fx(x - h)) / (2 * h)
            r.Push(["f'(" this.F(x) ")", this.F(Round((4 * d2 - d1) / 3, 8) + 0), 1], ["f(" this.F(x) ")", this.F(this.Pl(fx(x)))])
        } catch
            r.Push(["Derivada", "No está definida en ese punto", 1])
        try {
            n := 1000, h := (b - a) / n, s := fx(a) + fx(b), s2 := s
            loop n - 1 {
                y := fx(a + A_Index * h), s += (A_Index & 1 ? 4 : 2) * y
                if !(A_Index & 1)
                    s2 += (A_Index // 2 & 1 ? 4 : 2) * y
            }
            s *= h / 3, s2 *= 2 * h / 3                     ; Simpson con dos pasos: si difieren, la función no se porta bien
            if (Abs(s - s2) > 1e-5 * Max(1, Abs(s)))
                r.Push(["Integral", "≈ " this.F(Round(s, 3) + 0) "  (poco precisa: hay saltos o asíntotas)", 1])
            else
                r.Push(["Integral de " this.F(a) " a " this.F(b), this.F(Round(s, 8) + 0), 1])
        } catch
            r.Push(["Integral", "La función no está definida en todo el intervalo", 1])
        return r
    }

    static Tabla(v) {
        nd := Motor.Parse(v["f"]), a := this.N(v, "d", "Desde"), b := this.N(v, "h", "Hasta"), p := this.Pos(v, "p", "Paso"), Motor.ang := "RAD"
        if (b < a)
            Motor.Falla("«Desde» debe ser menor que «Hasta»")
        if ((b - a) / p > 500)
            Motor.Falla("Son demasiados valores: usá un paso más grande")
        r := []
        loop Floor((b - a) / p + 1e-9) + 1 {
            x := this.Pl(a + (A_Index - 1) * p)
            try y := this.F(this.Pl(Motor.Fin(Motor.Ev(nd, x))))
            catch
                y := "No definida"
            r.Push(["x = " this.F(x), y])
        }
        return r
    }

    ; ── Informática ────────────────────────────────────────────────────
    static Color(v) {
        t := Trim(v["c"])
        if RegExMatch(t, "i)^#?([0-9a-f]{6})$", &m)
            c := Integer("0x" m[1])
        else if RegExMatch(t, "i)^#?([0-9a-f])([0-9a-f])([0-9a-f])$", &m)
            c := Integer("0x" m[1] m[1] m[2] m[2] m[3] m[3])
        else if RegExMatch(t, "^\D*(\d{1,3})\D+(\d{1,3})\D+(\d{1,3})\D*$", &m) && Max(m[1] + 0, m[2] + 0, m[3] + 0) < 256
            c := m[1] << 16 | m[2] << 8 | m[3]
        else
            Motor.Falla("Escribí el color como #60CDFF o 96, 205, 255")
        r := (c >> 16 & 255) / 255, g := (c >> 8 & 255) / 255, b := (c & 255) / 255, mx := Max(r, g, b), mn := Min(r, g, b), d := mx - mn, l := (mx + mn) / 2
        h := d = 0 ? 0 : mx = r ? (g - b) / d : mx = g ? (b - r) / d + 2 : (r - g) / d + 4, h := Mod(Round(h * 60) + 360, 360)
        s := d = 0 ? 0 : d / (1 - Abs(2 * l - 1)), k := 1 - mx, q := (z) => Round(z * 100) "%"
        return [["HEX", Format("#{:06X}", c), 1, 0xFF000000 | c], ["RGB", "rgb(" (c >> 16 & 255) ", " (c >> 8 & 255) ", " (c & 255) ")", 1], ["HSL", "hsl(" h ", " q(s) ", " q(l) ")"], ["HSV", h "°, " q(mx ? d / mx : 0) ", " q(mx)]
            , ["CMYK", k = 1 ? "0%, 0%, 0%, 100%" : q((1 - r - k) / (1 - k)) ", " q((1 - g - k) / (1 - k)) ", " q((1 - b - k) / (1 - k)) ", " q(k)], ["AutoHotkey", Format("0x{:06X}", c)]
            , ["Opuesto", Format("#{:06X}", c ^ 0xFFFFFF), 0, 0xFF000000 | c ^ 0xFFFFFF], ["Texto encima", 0.299 * r + 0.587 * g + 0.114 * b > 0.57 ? "Se lee mejor en negro" : "Se lee mejor en blanco"]]
    }
    static Texto(v) {
        t := v["t"]
        if (t = "")
            Motor.Falla("Escribí un texto")
        StrReplace(RegExReplace(Trim(t), "\s+", " "), " ", " ", , &pa), n := StrPut(t, "UTF-8") - 1, b := Buffer(n + 1), StrPut(t, b, "UTF-8"), hx := bi := co := ""
        loop Min(n, 64) {
            c := NumGet(b, A_Index - 1, "uchar"), hx .= Format("{:02X} ", c), s := ""
            loop 8
                s .= c >> (8 - A_Index) & 1
            bi .= s " "
        }
        loop parse SubStr(t, 1, 40)
            co .= Ord(A_LoopField) " "
        DllCall("crypt32\CryptBinaryToStringW", "ptr", b, "uint", n, "uint", 0x40000001, "ptr", 0, "uint*", &z := 0)
        o := Buffer(z * 2), DllCall("crypt32\CryptBinaryToStringW", "ptr", b, "uint", n, "uint", 0x40000001, "ptr", o, "uint*", &z)
        mas := n > 64 ? "…" : "", al := ""
        loop parse t
            al := A_LoopField al
        r := [["Letras y signos", this.F(StrLen(t)), 1], ["Palabras", this.F(Trim(t) = "" ? 0 : pa + 1), 1], ["Bytes (UTF-8)", this.F(n)], ["Hexadecimal", RTrim(hx) mas], ["Códigos", RTrim(co) (StrLen(t) > 40 ? "…" : "")], ["Base64", StrGet(o)]]
        bi := RTrim(bi)
        loop Ceil(Min(n, 64) / 6)
            r.Push([A_Index = 1 ? "Binario" : "", RTrim(SubStr(bi, (A_Index - 1) * 54 + 1, 54)) (A_Index * 6 >= Min(n, 64) ? mas : "")])
        r.Push(["MAYÚSCULAS", StrUpper(t)], ["minúsculas", StrLower(t)], ["Al revés", al])
        return r
    }
    static Red(v) {
        if !RegExMatch(Trim(v["i"]), "^(\d+)\.(\d+)\.(\d+)\.(\d+)\s*(?:/\s*(\d+))?$", &m) || Max(m[1] + 0, m[2] + 0, m[3] + 0, m[4] + 0) > 255 || (m[5] != "" && m[5] > 32)
            Motor.Falla("Escribí la dirección como 192.168.1.10/24")
        p := m[5] = "" ? 24 : m[5] + 0, ip := m[1] << 24 | m[2] << 16 | m[3] << 8 | m[4], ms := 0xFFFFFFFF << (32 - p) & 0xFFFFFFFF, re := ip & ms, br := re | ~ms & 0xFFFFFFFF
        t := (q) => (q >> 24 & 255) "." (q >> 16 & 255) "." (q >> 8 & 255) "." (q & 255)
        a := m[1] + 0, priv := a = 10 || a = 172 && m[2] >= 16 && m[2] <= 31 || a = 192 && m[2] = 168
        return [["Red", t(re) "/" p, 1], ["Equipos posibles", this.F(p >= 31 ? 2 ** (32 - p) : br - re - 1), 1], ["Primero · Último", p >= 31 ? t(re) "  ·  " t(br) : t(re + 1) "  ·  " t(br - 1)], ["Difusión (broadcast)", t(br)], ["Máscara", t(ms)], ["Máscara inversa", t(~ms & 0xFFFFFFFF)], ["Tipo", a = 127 ? "Este mismo equipo" : priv ? "Privada (red local)" : "Pública o especial"]]
    }
    static Descarga(v) {
        b := this.Pos(v, "t", "Tamaño") * [1e6, 1e9, 1e12][v["u"]], q := this.Pos(v, "v", "Velocidad"), s := Ceil(b * 8 / (q * 1e6))
        t := s >= 86400 ? s // 86400 " d " : "", t .= s >= 3600 ? Mod(s // 3600, 24) " h " : "", t .= s >= 60 ? Mod(s // 60, 60) " min " : "", t .= Mod(s, 60) " s"
        return [["Tiempo", t, 1], ["Velocidad real", this.F(Round(q / 8, 2) + 0) " MB por segundo", 1], ["Nota", "Es el mínimo teórico: suele tardar un poco más"]]
    }
    static Unix(v) {
        t := Trim(v["f"]), dif := DateDiff(A_Now, A_NowUTC, "Minutes")
        if RegExMatch(t, "^-?\d+$") {
            s := Integer(t), s := Abs(s) > 99999999999 ? s // 1000 : s
            if (s < -11644473600 || s > 253402300799)
                Motor.Falla("Fecha fuera de rango")
            u := DateAdd("19700101000000", s, "Seconds"), f := (z) => FormatTime(z, "dd/MM/yyyy HH:mm:ss")
            return [["Hora de tu zona", f(DateAdd(u, dif, "Minutes")), 1], ["Hora universal (UTC)", f(u), 1], ["Día", this.Dia(DateAdd(u, dif, "Minutes"))]]
        }
        if !RegExMatch(t, "^(\S+)(?:\s+(\d{1,2}):(\d{2})(?::(\d{2}))?)?$", &m) || m[2] != "" && (m[2] > 23 || m[3] > 59)
            Motor.Falla("Escribí un número o una fecha como 31/12/2026 18:30")
        s := DateDiff(this.Fecha(m[1]) Format("{:02}{:02}{:02}", m[2] = "" ? 0 : m[2], m[3] = "" ? 0 : m[3], m[4] = "" ? 0 : m[4]), "19700101000000", "Seconds") - dif * 60
        return [["Segundos", String(s), 1], ["Milisegundos", String(s * 1000), 1]]
    }

    ; ── Geometría ──────────────────────────────────────────────────────
    static Pos(v, k, n) {
        q := this.N(v, k, n)
        if (q <= 0)
            Motor.Falla("«" n "» debe ser mayor que cero")
        return q
    }
    static F8(q) => this.F(Round(q, 8) + 0)
    static Circulo(v) {
        r := this.Pos(v, "r", "Radio")
        return [["Área", this.F8(Motor.PI * r * r), 1], ["Perímetro", this.F8(2 * Motor.PI * r), 1], ["Diámetro", this.F(2 * r)]]
    }
    static Rectang(v) {
        b := this.Pos(v, "b", "Base"), a := this.Pos(v, "a", "Altura")
        return [["Área", this.F8(a * b), 1], ["Perímetro", this.F8(2 * (a + b)), 1], ["Diagonal", this.F8(Sqrt(a * a + b * b))]]
    }
    static Triang(v) {
        a := this.Pos(v, "a", "Lado a"), b := this.Pos(v, "b", "Lado b"), c := this.Pos(v, "c", "Lado c")
        if (a + b <= c || a + c <= b || b + c <= a)
            Motor.Falla("Con esos lados no se puede formar un triángulo")
        s := (a + b + c) / 2, g(x, y, z) => this.F(Round(ACos(Max(-1, Min(1, (y * y + z * z - x * x) / (2 * y * z)))) * 180 / Motor.PI, 4) + 0) "°"
        q := this.Orden([a, b, c]), e := q[1] ** 2 + q[2] ** 2 - q[3] ** 2, cero := Abs(e) < 1e-9 * q[3] ** 2
        return [["Área", this.F8(Sqrt(Max(0, s * (s - a) * (s - b) * (s - c)))), 1], ["Perímetro", this.F8(a + b + c), 1]
            , ["Ángulos A · B · C", g(a, b, c) "  ·  " g(b, a, c) "  ·  " g(c, a, b)]
            , ["Tipo", (a = b && b = c ? "Equilátero" : a = b || b = c || a = c ? "Isósceles" : "Escaleno") ", " (cero ? "rectángulo" : e > 0 ? "acutángulo" : "obtusángulo")]]
    }
    static Pitag(v) {
        vac := 0
        for k in ["a", "b", "c"]
            vac += Trim(v[k]) = ""
        if (vac != 1)
            Motor.Falla("Dejá vacío solo el lado que querés calcular")
        if (Trim(v["c"]) = "")
            return [["Hipotenusa", this.F8(Sqrt(this.Pos(v, "a", "Cateto a") ** 2 + this.Pos(v, "b", "Cateto b") ** 2)), 1]]
        k := Trim(v["a"]) = "" ? "b" : "a", c := this.Pos(v, "c", "Hipotenusa"), q := this.Pos(v, k, "Cateto " k)
        if (c <= q)
            Motor.Falla("La hipotenusa debe ser el lado más largo")
        return [["Cateto " (k = "a" ? "b" : "a"), this.F8(Sqrt(c * c - q * q)), 1]]
    }
    static Polig(v) {
        n := this.Ent(v, "n", "Lados", 3, 10000), l := this.Pos(v, "l", "Lado"), a := l / (2 * Tan(Motor.PI / n))
        return [["Área", this.F8(n * l * a / 2), 1], ["Perímetro", this.F8(n * l), 1], ["Apotema", this.F8(a)], ["Ángulo interior", this.F(Round((n - 2) * 180 / n, 6) + 0) "°"]]
    }
    static Caja3(v) {
        l := this.Pos(v, "l", "Largo"), a := this.Pos(v, "a", "Ancho"), h := this.Pos(v, "h", "Alto")
        return [["Volumen", this.F8(l * a * h), 1], ["En litros (si son cm)", this.F8(l * a * h / 1000) " l", 1], ["Superficie", this.F8(2 * (l * a + l * h + a * h))], ["Diagonal", this.F8(Sqrt(l * l + a * a + h * h))]]
    }
    static Redondos(v) {
        r := this.Pos(v, "r", "Radio"), h := this.Pos(v, "h", "Altura"), P := Motor.PI
        return [["Volumen del cilindro", this.F8(P * r * r * h), 1], ["Volumen del cono", this.F8(P * r * r * h / 3), 1], ["Volumen de la esfera", this.F8(4 / 3 * P * r ** 3), 1]
            , ["Superficie del cilindro", this.F8(2 * P * r * (r + h))], ["Superficie del cono", this.F8(P * r * (r + Sqrt(r * r + h * h)))], ["Superficie de la esfera", this.F8(4 * P * r * r)]]
    }

    ; ── Física y hogar ─────────────────────────────────────────────────
    static Ohm(v) {
        q := Map(), n := 0
        for k, z in Map("v", "Tensión", "i", "Corriente", "r", "Resistencia", "p", "Potencia")
            if (Trim(v[k]) != "")
                q[k] := this.Pos(v, k, z), n++
        if (n != 2)
            Motor.Falla("Completá exactamente dos valores")
        h := (x) => q.Has(x)
        V1 := h("v") ? q["v"] : h("i") && h("r") ? q["i"] * q["r"] : h("i") ? q["p"] / q["i"] : Sqrt(q["p"] * q["r"])
        I1 := h("i") ? q["i"] : h("r") ? V1 / q["r"] : q["p"] / V1
        return [["Tensión", this.F8(V1) " V", 1], ["Corriente", this.F8(I1) " A", 1], ["Resistencia", this.F8(h("r") ? q["r"] : V1 / I1) " Ω", 1], ["Potencia", this.F8(V1 * I1) " W", 1]]
    }
    static Luz(v) {
        k := this.Pos(v, "w", "Potencia") * this.Pos(v, "h", "Horas por día") * this.Pos(v, "d", "Días") / 1000, p := this.N(v, "p", "Precio del kWh")
        return [["Costo", this.M(k * p), 1], ["Consumo", this.F8(k) " kWh", 1], ["Costo por día", this.M(k * p / this.N(v, "d"))]]
    }
    static Nafta(v) {
        l := this.Pos(v, "k", "Distancia") * this.Pos(v, "l", "Consumo") / 100, p := this.N(v, "p", "Precio por litro"), n := this.Ent(v, "n", "Personas", 1, 100)
        r := [["Costo del viaje", this.M(l * p), 1], ["Combustible", this.F8(l) " l", 1], ["Costo por km", this.M(l * p / this.N(v, "k"))]]
        if (n > 1)
            r.Push(["Por persona", this.M(l * p / n), 1])
        return r
    }
    static Movim(v) {
        v0 := this.N(v, "v", "Velocidad inicial"), a := this.N(v, "a", "Aceleración"), t := this.N(v, "t", "Tiempo")
        if (t < 0)
            Motor.Falla("El tiempo no puede ser negativo")
        f := v0 + a * t
        return [["Velocidad final", this.F8(f) " m/s", 1], ["Desplazamiento", this.F8(v0 * t + a * t * t / 2) " m", 1], ["En km/h", this.F8(f * 3.6) " km/h"]]
    }
    static VelMed(v) {
        d := this.Pos(v, "d", "Distancia")
        if !RegExMatch(Trim(v["t"]), "^(\d+):([0-5]?\d)$", &m) || !(t := m[1] + m[2] / 60)
            Motor.Falla("Escribí el tiempo como 1:45")
        s := Round(t * 3600 / d)
        return [["Velocidad media", this.F(Round(d / t, 4) + 0) " km/h", 1], ["Ritmo", (s // 60) ":" Format("{:02}", Mod(s, 60)) " min por km", 1], ["En m/s", this.F(Round(d / t / 3.6, 4) + 0)]]
    }

    ; ── Matrices ───────────────────────────────────────────────────────
    static Mat(t, nom) {
        m := []
        loop parse StrReplace(Trim(t, " `t`;"), "`n", ";"), ";"
            m.Push(Motor.Lista(A_LoopField))
        for f in m
            if (f.Length != m[1].Length)
                Motor.Falla("Las filas de " nom " no tienen el mismo largo")
        return m
    }
    static MTxt(titulo, m) {
        r := []
        for f in m {
            s := ""
            for q in f
                s .= (A_Index > 1 ? "     " : "") this.F(this.Pl(q))
            r.Push([A_Index = 1 ? titulo : "", s, 1])
        }
        return r
    }
    static MatOp(v) {
        A := this.Mat(v["A"], "A"), B := this.Mat(v["B"], "B"), o := v["o"]
        if (o = 4)
            t := A, A := B, B := t
        r := []
        if (o <= 2) {
            if (A.Length != B.Length || A[1].Length != B[1].Length)
                Motor.Falla("A y B deben tener el mismo tamaño")
            for f in A {
                q := [], i := A_Index
                for z in f
                    q.Push(Motor.Sum(z, o = 1 ? B[i][A_Index] : -B[i][A_Index]))
                r.Push(q)
            }
        } else {
            if (A[1].Length != B.Length)
                Motor.Falla("Las columnas de la primera deben coincidir con las filas de la segunda")
            for f in A {
                q := []
                loop B[1].Length {
                    c := A_Index, s := 0
                    for z in f
                        s := Motor.Sum(s, Motor.Mul(z, B[A_Index][c]))
                    q.Push(s)
                }
                r.Push(q)
            }
        }
        return this.MTxt(["A + B", "A - B", "A × B", "B × A"][o], r)
    }
    static MatUna(v) {
        A := this.Mat(v["A"], "A"), n := A.Length, c := A[1].Length, cua := n = c, m := [], T := [], tz := 0
        for f in A {
            q := [], i := A_Index
            for z in f
                q.Push(Float(z))
            if cua {
                tz := Motor.Sum(tz, f[i])
                loop n
                    q.Push(A_Index = i ? 1.0 : 0.0)
            }
            m.Push(q)
        }
        loop c {
            q := [], j := A_Index
            for f in A
                q.Push(f[j])
            T.Push(q)
        }
        rk := this.Gauss(m, c, &dt), r := []
        if cua
            r.Push(["Determinante", this.F(rk < n ? 0 : this.Pl(dt)), 1], ["Traza", this.F(tz)])
        r.Push(["Rango", String(rk)], ["Tamaño", n " × " c])
        r.Push(this.MTxt("Transpuesta", T)*)
        if (cua && rk = n) {
            inv := []
            for f in m {
                q := []
                loop n
                    q.Push(f[n + A_Index])
                inv.Push(q)
            }
            r.Push(this.MTxt("Inversa", inv)*)
        } else if cua
            r.Push(["Inversa", "No tiene (determinante 0)"])
        return r
    }
    static Vect(v) {
        A := Motor.Lista(v["A"]), B := Motor.Lista(v["B"]), d := 0, na := 0, nb := 0, s := ""
        if (A.Length != B.Length)
            Motor.Falla("u y v deben tener la misma cantidad de componentes")
        for z in A
            q := B[A_Index], d := Motor.Sum(d, Motor.Mul(z, q)), na += z * z, nb += q * q, s .= (A_Index > 1 ? "; " : "") this.F(Motor.Sum(z, q))
        r := [["Producto escalar", this.F(d), 1], ["u + v", "(" s ")"], ["|u|", this.F(Sqrt(na))], ["|v|", this.F(Sqrt(nb))]]
        if (na && nb)
            r.Push(["Ángulo", this.F(Round(ACos(Max(-1, Min(1, d / Sqrt(na * nb)))) * 180 / Motor.PI, 8) + 0) "°"])
        if (A.Length = 3)
            r.Push(["Producto vectorial", "(" this.F(A[2] * B[3] - A[3] * B[2]) "; " this.F(A[3] * B[1] - A[1] * B[3]) "; " this.F(A[1] * B[2] - A[2] * B[1]) ")", 1])
        return r
    }

    ; ── Estadística ────────────────────────────────────────────────────
    static Orden(L) {
        s := ""
        for q in L
            s .= Format("{:.17g}", q) "`n"
        r := []
        loop parse Sort(RTrim(s, "`n"), "N"), "`n"
            r.Push(Float(InStr(A_LoopField, ".") || !InStr(A_LoopField, "e") ? A_LoopField : StrReplace(A_LoopField, "e", ".0e")))
        return r
    }
    static Cuan(L, p) {                                     ; igual que CUARTIL.INC de Excel
        k := (L.Length - 1) * p + 1, i := Floor(k)
        return i >= L.Length ? L[-1] : L[i] + (k - i) * (L[i + 1] - L[i])
    }
    static Resumen(v) {
        L := Motor.Lista(v["d"]), n := L.Length, su := 0
        if (n > 5000)
            Motor.Falla("Hasta 5.000 datos")
        for q in L
            su := Motor.Sum(su, q)
        m := su / n, s2 := 0, fr := Map(), mx := 0
        for q in L {
            s2 += (q - m) ** 2, k := this.F(q, "Auto"), fr[k] := fr.Get(k, 0) + 1
            mx := Max(mx, fr[k])
        }
        O := this.Orden(L), mo := "", cm := 0
        for q in O {
            k := this.F(q, "Auto")
            if (fr.Get(k, 0) = mx)
                cm++, mo .= (mo = "" ? "" : " · ") k, fr[k] := -1
        }
        r := [["Media", this.F(this.Pl(m)), 1], ["Mediana", this.F(this.Pl(this.Cuan(O, 0.5))), 1]
            , ["Moda", mx = 1 ? "No hay (todos distintos)" : cm > 6 ? cm " valores" : mo], ["Cantidad", this.F(n)], ["Suma", this.F(su)]
            , ["Mínimo · Máximo", this.F(this.Pl(O[1])) "  ·  " this.F(this.Pl(O[-1]))], ["Rango", this.F(this.Pl(O[-1] - O[1]))]
            , ["Cuartiles Q1 · Q3", this.F(this.Pl(this.Cuan(O, 0.25))) "  ·  " this.F(this.Pl(this.Cuan(O, 0.75)))]]
        if (n > 1)
            r.Push(["Desvío muestral", this.F(this.Pl(Sqrt(s2 / (n - 1))))], ["Varianza muestral", this.F(this.Pl(s2 / (n - 1)))])
        r.Push(["Desvío poblacional", this.F(this.Pl(Sqrt(s2 / n)))], ["Varianza poblacional", this.F(this.Pl(s2 / n))])
        if (m != 0 && n > 1)
            r.Push(["Coef. de variación", this.F(Round(Sqrt(s2 / (n - 1)) / Abs(m) * 100, 4) + 0) " %"])
        return r
    }
    static Regresion(v) {
        X := Motor.Lista(v["x"]), Y := Motor.Lista(v["y"]), n := X.Length
        if (n != Y.Length)
            Motor.Falla("X tiene " n " valores e Y tiene " Y.Length)
        if (n < 2)
            Motor.Falla("Se necesitan al menos 2 puntos")
        sx := sy := xx := yy := xy := 0
        for q in X
            sx += q, sy += Y[A_Index]
        mx := sx / n, my := sy / n
        for q in X
            z := Y[A_Index], xx += (q - mx) ** 2, yy += (z - my) ** 2, xy += (q - mx) * (z - my)
        if (xx = 0)
            Motor.Falla("Todos los valores de X son iguales")
        b := this.Pl(xy / xx), a := this.Pl(my - b * mx)
        r := [["Recta", "y = " this.F(Round(b, 8) + 0) "x " (a < 0 ? "-" : "+") " " this.F(Round(Abs(a), 8) + 0), 1], ["Pendiente", this.F(b)], ["Ordenada al origen", this.F(a)]]
        if (yy != 0)
            c := xy / Sqrt(xx * yy), r.Push(["Correlación r", this.F(this.Pl(c))], ["R²", this.F(this.Pl(c * c))])
        return r
    }
    static Phi(z) {                                         ; función de distribución normal
        t := Abs(z), s := t, k := t
        if (t > 8)
            return z > 0 ? 1.0 : 0.0
        loop 200 {
            k *= t * t / (2 * A_Index + 1), s += k
            if (k < 1e-17)
                break
        }
        p := s * Exp(-t * t / 2) / Sqrt(2 * Motor.PI)
        return z >= 0 ? 0.5 + p : 0.5 - p
    }
    static Pc(p) => this.F(Round(p * 100, 6) + 0) " %"
    static Normal(v) {
        m := this.N(v, "m", "Media"), s := this.N(v, "s", "Desvío"), x := this.N(v, "x", "Valor x")
        if (s <= 0)
            Motor.Falla("El desvío debe ser mayor que cero")
        z := (x - m) / s, p := this.Phi(z)
        return [["P(X ≤ " this.F(x) ")", this.Pc(p), 1], ["P(X > " this.F(x) ")", this.Pc(1 - p), 1], ["Puntaje z", this.F(this.Pl(z))]]
    }
    static Binomial(v) {
        n := this.Ent(v, "n", "Intentos", 1, 1000), k := this.Ent(v, "k", "Éxitos", 0, n), p := this.N(v, "p", "Probabilidad") / 100
        if (p < 0 || p > 1)
            Motor.Falla("La probabilidad va de 0 a 100")
        pk := 0, ac := 0, lg := 0.0
        loop k + 1 {
            i := A_Index - 1
            if i
                lg += Ln((n - i + 1) / i)
            q := p = 0 ? i = 0 : p = 1 ? i = n : Exp(lg + i * Ln(p) + (n - i) * Ln(1 - p))
            ac += q, pk := q
        }
        ac := Min(1, ac)
        return [["P(X = " k ")", this.Pc(pk), 1], ["P(X ≤ " k ")", this.Pc(ac)], ["P(X ≥ " k ")", this.Pc(1 - ac + pk)], ["Valor esperado", this.F(this.Pl(n * p))], ["Desvío", this.F(this.Pl(Sqrt(n * p * (1 - p))))]]
    }

    ; ── Finanzas ───────────────────────────────────────────────────────
    static M(q) => "$ " Motor.Sep(Format("{:.2f}", Round(q, 2)), true)
    static Iva(v) {
        i := this.N(v, "i", "Importe"), a := this.N(v, "a", "Alícuota")
        if (a <= -100)
            Motor.Falla("Alícuota no válida")
        ne := v["t"] = 1 ? i : i / (1 + a / 100)
        return [["Final con IVA", this.M(ne * (1 + a / 100)), 1], ["Neto sin IVA", this.M(ne), 1], ["IVA", this.M(ne * a / 100)]]
    }
    static Porc(v) {
        a := this.N(v, "a", "A"), b := this.N(v, "b", "B"), A1 := this.F(a), B1 := this.F(b)
        r := [["El " A1 " % de " B1, this.F(this.Pl(a * b / 100)), 1], [B1 " más " A1 " %", this.F(this.Pl(b * (1 + a / 100)))], [B1 " menos " A1 " %", this.F(this.Pl(b * (1 - a / 100)))]]
        if b
            r.Push([A1 " sobre " B1, this.F(this.Pl(a / b * 100)) " %", 1])
        if a
            r.Push(["De " A1 " a " B1, (b > a ? "+" : "") this.F(this.Pl((b - a) / Abs(a) * 100)) " %"], [B1 " es el " A1 " % de", this.F(this.Pl(b * 100 / a))])
        return r
    }
    static Desc(v) {
        p := this.N(v, "p", "Precio"), d := this.N(v, "d", "Descuento"), e := Trim(v["e"]) = "" ? 0 : this.N(v, "e")
        f := p * (1 - d / 100) * (1 - e / 100)
        r := [["Precio final", this.M(f), 1], ["Ahorrás", this.M(p - f), 1]]
        if p
            r.Push(["Descuento total", this.F(this.Pl((p - f) / p * 100)) " %"])
        return r
    }
    static Prestamo(v) {
        m := this.N(v, "m", "Monto"), t := this.N(v, "t", "Tasa") / 1200, n := this.Ent(v, "n", "Cuotas", 1, 600)
        if (t < 0)
            Motor.Falla("La tasa no puede ser negativa")
        c := t = 0 ? m / n : m * t / (1 - (1 + t) ** -n), s := m
        r := [["Cuota mensual", this.M(c), 1], ["Total a pagar", this.M(c * n), 1], ["Intereses", this.M(c * n - m)], ["Tasa efectiva anual (TEA)", this.F(Round(((1 + t) ** 12 - 1) * 100, 2) + 0) " %"]]
        loop Min(n, 120) {
            i := s * t, s -= c - i
            r.Push(["Cuota " A_Index, "Interés " this.M(i) "   ·   Capital " this.M(c - i) "   ·   Saldo " this.M(Abs(s) < 0.005 ? 0 : s)])
        }
        return r
    }
    static Interes(v) {
        c := this.N(v, "c", "Capital"), t := this.N(v, "t", "Tasa") / 1200, n := this.Ent(v, "n", "Meses", 1, 1200), a := Trim(v["a"]) = "" ? 0 : this.N(v, "a")
        s := c + 0.0
        loop n
            s := s * (1 + t) + a
        ap := c + a * n
        return [["Total final", this.M(s), 1], ["Ganancia", this.M(s - ap), 1], ["Total aportado", this.M(ap)], ["Tasa efectiva anual (TEA)", this.F(Round(((1 + t) ** 12 - 1) * 100, 2) + 0) " %"]]
    }
    static Margen(v) {
        c := this.N(v, "c", "Costo"), p := this.N(v, "v", "Precio de venta"), r := [["Ganancia", this.M(p - c), 1]]
        if p
            r.Push(["Margen sobre la venta", this.F(Round((p - c) / p * 100, 4) + 0) " %"])
        if c
            r.Push(["Recargo sobre el costo", this.F(Round((p - c) / c * 100, 4) + 0) " %"])
        return r
    }
    static Propina(v) {
        t := this.N(v, "t", "Total"), p := this.N(v, "p", "Propina"), n := this.Ent(v, "n", "Personas", 1, 1000), f := t * (1 + p / 100)
        return [["Cada persona paga", this.M(f / n), 1], ["Total con propina", this.M(f)], ["Propina", this.M(t * p / 100)]]
    }

    static Cuotas(v) {
        p := this.Pos(v, "p", "Precio de contado"), c := this.Pos(v, "c", "Valor de cada cuota"), n := this.Ent(v, "n", "Cuotas", 1, 120), i := this.N(v, "i", "Inflación") / 100, h := 0
        if (i <= -1)
            Motor.Falla("Inflación no válida")
        loop n
            h += c / (1 + i) ** A_Index
        ig := Abs(h - p) < 0.005 * p
        return [["Conviene", ig ? "Da casi lo mismo" : h < p ? "En cuotas" : "De contado", 1], ["Las cuotas, en plata de hoy", this.M(h), 1], ["Diferencia", this.M(Abs(p - h))], ["Total que pagás en cuotas", this.M(c * n)], ["Recargo sin contar inflación", this.F(Round((c * n / p - 1) * 100, 2) + 0) " %"], ["Supuesto", "La primera cuota se paga dentro de un mes"]]
    }
    static Inflacion(v) {
        m := this.N(v, "m", "Importe"), i := this.N(v, "i", "Inflación") / 100, n := this.Ent(v, "n", "Meses", 1, 600)
        if (i <= -1)
            Motor.Falla("Inflación no válida")
        f := (1 + i) ** n
        return [["Para comprar lo mismo vas a necesitar", this.M(m * f), 1], ["Ese importe va a valer, en plata de hoy", this.M(m / f), 1], ["Inflación acumulada", this.F(Round((f - 1) * 100, 2) + 0) " %"], ["Equivale por año a", this.F(Round(((1 + i) ** 12 - 1) * 100, 2) + 0) " %"]]
    }
    static Conviene(v) {
        a := this.Pos(v, "a", "Precio A") / this.Pos(v, "ca", "Cantidad A"), b := this.Pos(v, "b", "Precio B") / this.Pos(v, "cb", "Cantidad B")
        return [["Conviene", Abs(a - b) < 1e-9 * a ? "Los dos igual" : a < b ? "El A" : "El B", 1], ["Es más barato en", this.F(Round((1 - Min(a, b) / Max(a, b)) * 100, 2) + 0) " %", 1], ["Precio por unidad A", "$ " this.F(this.Cif(a))], ["Precio por unidad B", "$ " this.F(this.Cif(b))]]
    }
    static Aumento(v) {
        a := this.Pos(v, "a", "Antes"), b := this.N(v, "b", "Después"), i := Trim(v["i"]) = "" ? 0 : this.N(v, "i") / 100, q := b / a - 1
        if (i <= -1)
            Motor.Falla("Inflación no válida")
        re := (1 + q) / (1 + i) - 1
        return [["Cambio", this.F(Round(q * 100, 2) + 0) " %", 1], ["Cambio real, contra la inflación", this.F(Round(re * 100, 2) + 0) " %", 1], ["Diferencia", this.M(b - a)], ["Para empatarle a la inflación", this.M(a * (1 + i))]]
    }
    static Plazo(v) {
        c := this.Pos(v, "c", "Capital"), t := this.N(v, "t", "Tasa") / 100, d := this.Ent(v, "d", "Días", 1, 3650), i := c * t * d / 365
        return [["Cobrás al vencer", this.M(c + i), 1], ["Interés", this.M(i), 1], ["Rendimiento del período", this.F(Round(t * d / 365 * 100, 4) + 0) " %"], ["Tasa efectiva anual (TEA)", this.F(Round(((1 + t * d / 365) ** (365 / d) - 1) * 100, 2) + 0) " %"]]
    }
    ; ── Fechas ─────────────────────────────────────────────────────────
    static dias := ["domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado"]
    static Fecha(t) {
        if (Trim(t) = "")
            Motor.Falla("Completá la fecha")
        if !RegExMatch(Trim(t), "^(\d{1,2})[/\-. ](\d{1,2})[/\-. ](\d{4})$", &m)
            Motor.Falla("Escribí la fecha como 31/12/2026")
        s := m[3] Format("{:02}{:02}", m[2], m[1])
        if (m[3] < 1601 || !IsTime(s))
            Motor.Falla("Esa fecha no existe")
        return s
    }
    static FT(s) => SubStr(s, 7, 2) "/" SubStr(s, 5, 2) "/" SubStr(s, 1, 4)
    static Dia(s) => this.dias[FormatTime(s, "WDay")]
    static UltDia(y, m) => m = 2 ? (Mod(y, 4) = 0 && (Mod(y, 100) != 0 || Mod(y, 400) = 0) ? 29 : 28) : (m = 4 || m = 6 || m = 9 || m = 11) ? 30 : 31
    static MasMeses(s, n) {
        t := SubStr(s, 1, 4) * 12 + SubStr(s, 5, 2) - 1 + n, y := t // 12, m := Mod(t, 12) + 1
        if (y < 1601 || y > 9999)
            Motor.Falla("Fecha fuera de rango")
        return Format("{:04}{:02}{:02}", y, m, Min(SubStr(s, 7, 2) + 0, this.UltDia(y, m)))
    }
    static AMD(a, b) {                                      ; años, meses y días entre dos fechas (a ≤ b)
        n := (SubStr(b, 1, 4) - SubStr(a, 1, 4)) * 12 + SubStr(b, 5, 2) - SubStr(a, 5, 2)
        if (n > 0 && this.MasMeses(a, n) > b)
            n--
        return [n // 12, Mod(n, 12), DateDiff(b, this.MasMeses(a, n), "Days")]
    }
    static AMDt(q) => q[1] (q[1] = 1 ? " año, " : " años, ") q[2] (q[2] = 1 ? " mes y " : " meses y ") q[3] (q[3] = 1 ? " día" : " días")
    static FDif(v) {
        a := this.Fecha(v["a"]), b := this.Fecha(v["b"])
        if (a > b)
            t := a, a := b, b := t
        d := DateDiff(b, a, "Days"), w := FormatTime(a, "WDay"), h := (d // 7) * 5
        loop Mod(d, 7) {                                    ; desde el día siguiente, lunes a viernes
            z := Mod(w - 1 + A_Index, 7) + 1
            h += z != 1 && z != 7
        }
        return [["Días", this.F(d), 1], ["Equivale a", this.AMDt(this.AMD(a, b)), 1], ["Semanas", this.F(d // 7) " y " Mod(d, 7) " días"], ["Días hábiles", this.F(h) "  (lunes a viernes, sin contar feriados)"], ["Horas", this.F(d * 24)]]
    }
    static FSum(v) {
        q := []
        for k in ["y", "m", "d"]
            q.Push(Trim(v[k]) = "" ? 0 : Motor.Ent(Motor.Val(v[k])))
        if (Abs(q[1]) > 9999 || Abs(q[2]) > 99999 || Abs(q[3]) > 3000000)
            Motor.Falla("Fecha fuera de rango")
        s := this.MasMeses(this.Fecha(v["a"]), q[1] * 12 + q[2])
        try s := SubStr(DateAdd(s, q[3], "Days"), 1, 8)
        catch
            Motor.Falla("Fecha fuera de rango")
        if (s = "")
            Motor.Falla("Fecha fuera de rango")
        return [["Fecha", this.FT(s), 1], ["Día", this.Dia(s), 1], ["Semana del año", SubStr(FormatTime(s, "YWeek"), 5) + 0], ["Día del año", FormatTime(s, "YDay") + 0]]
    }
    static Edad(v) {
        a := this.Fecha(v["a"]), h := FormatTime(, "yyyyMMdd")
        if (a > h)
            Motor.Falla("Esa fecha todavía no llegó")
        q := this.AMD(a, h), c := this.MasMeses(a, (q[1] + 1) * 12)
        if (SubStr(a, 5) = SubStr(h, 5))
            c := h
        f := DateDiff(c, h, "Days")
        return [["Edad", this.AMDt(q), 1], ["Días vividos", this.F(DateDiff(h, a, "Days")), 1], ["Naciste un", this.Dia(a)], ["Próximo cumpleaños", f = 0 ? "¡Es hoy!" : this.FT(c) "  (" this.Dia(c) ", faltan " f (f = 1 ? " día)" : " días)")]]
    }
    static Horas(v) {
        s := 0, n := 0
        loop parse RegExReplace(Trim(v["h"]), "[\s;+]+", " "), " " {
            if !RegExMatch(A_LoopField, "^(-?)(\d+):([0-5]\d)(?::([0-5]\d))?$", &m)
                Motor.Falla("Escribí las horas como 8:30")
            s += (m[1] = "-" ? -1 : 1) * (m[2] * 3600 + m[3] * 60 + (m[4] = "" ? 0 : m[4])), n++
        }
        a := Abs(s), g := s < 0 ? "-" : ""
        t(q) => (q // 3600) ":" Format("{:02}", Mod(q // 60, 60)) (Mod(q, 60) ? ":" Format("{:02}", Mod(q, 60)) : "")
        return [["Total", g t(a), 1], ["En horas decimales", this.F(Round(s / 3600, 6) + 0), 1], ["Minutos", this.F(this.Pl(s / 60))], ["Promedio", g t(a // n)]]
    }

    ; ── Números ────────────────────────────────────────────────────────
    static Primos(v) {
        n := this.Ent(v, "n", "Número", 1, 1000000000000), q := n, f := [], p := 2
        while (p * p <= q) {
            e := 0
            while (Mod(q, p) = 0)
                q //= p, e++
            if e
                f.Push([p, e])
            p += p = 2 ? 1 : 2
        }
        if (q > 1)
            f.Push([q, 1])
        s := "", dv := [1], su := 1
        for z in f {
            s .= (A_Index > 1 ? " × " : "") this.F(z[1]) (z[2] > 1 ? this.Sup(z[2]) : ""), nv := []
            for d in dv {
                k := d
                loop z[2] + 1
                    nv.Push(k), k *= z[1]
            }
            dv := nv
        }
        O := this.Orden(dv), l := "", su := 0
        for d in O {
            su += Integer(d)
            if (A_Index <= 60)
                l .= (A_Index > 1 ? "  " : "") this.F(Integer(d))
        }
        r := [["Factores primos", n = 1 ? "1" : s, 1], ["¿Es primo?", f.Length = 1 && f[1][2] = 1 ? "Sí" : "No", 1], ["Cantidad de divisores", String(dv.Length)], ["Suma de divisores", this.F(su)]]
        ren := ""
        loop parse l, " " {                                 ; reparte los divisores en renglones
            if (A_LoopField = "")
                continue
            if (StrLen(ren) > 52)
                r.Push([IsSet(ya) ? "" : "Divisores", ren]), ya := 1, ren := ""
            ren .= (ren = "" ? "" : "  ·  ") A_LoopField
        }
        r.Push([IsSet(ya) ? "" : "Divisores", ren (dv.Length > 60 ? "  …" : "")])
        return r
    }
    static Sup(n) {
        s := ""
        loop parse String(n)
            s .= SubStr("⁰¹²³⁴⁵⁶⁷⁸⁹", A_LoopField + 1, 1)
        return s
    }
    static Tres(v) {
        a := this.N(v, "a", "A"), b := this.N(v, "b", "B"), c := this.N(v, "c", "C")
        return [["Resultado", this.F(this.Pl(v["t"] = 1 ? Motor.Div(Motor.Mul(b, c), a) : Motor.Div(Motor.Mul(a, b), c))), 1]]
    }
    static Bases(v) {
        t := StrUpper(RegExReplace(v["n"], "\s")), d := this.Ent(v, "d", "Base de origen", 2, 36), a := this.Ent(v, "a", "Base de destino", 2, 36), n := 0
        g := SubStr(t, 1, 1) = "-", t := LTrim(t, "-"), dig := "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"
        if (t = "")
            Motor.Falla("Completá el número")
        loop parse t {
            k := InStr(dig, A_LoopField) - 1
            if (k < 0 || k >= d)
                Motor.Falla("«" A_LoopField "» no existe en base " d)
            if (n > (9223372036854775807 - k) // d)
                Motor.Falla("Número demasiado grande")
            n := n * d + k
        }
        s := n ? "" : "0", q := n
        while q
            s := SubStr(dig, Mod(q, a) + 1, 1) s, q //= a
        return [["En base " a, (g ? "-" : "") s, 1], ["En decimal", this.F(g ? -n : n), 1]]
    }
    static Letras(v) {
        x := this.N(v, "n", "Importe"), g := x < 0 ? "menos " : "", x := Abs(x)
        if (x >= 1000000000000)
            Motor.Falla("Hasta 999.999.999.999")
        n := Integer(Floor(x)), c := Round((x - n) * 100)
        if (c = 100)
            n++, c := 0
        if (v["m"] = 1)
            s := this.EnLetras(n, true) (n && Mod(n, 1000000) = 0 ? " de" : "") (n = 1 ? " peso" : " pesos") " con " Format("{:02}", c) "/100"
        else
            s := this.EnLetras(n, false) (c ? " con " this.EnLetras(c, false) : "")
        s := g s, s := StrUpper(SubStr(s, 1, 1)) SubStr(s, 2), r := [], ren := ""
        loop parse s, " " {
            if (StrLen(ren) + StrLen(A_LoopField) > 46)
                r.Push([r.Length ? "" : "En letras", ren, 1]), ren := ""
            ren .= (ren = "" ? "" : " ") A_LoopField
        }
        r.Push([r.Length ? "" : "En letras", ren, 1], ["Copiar todo en un renglón", s], ["En mayúsculas", StrUpper(s)])
        return r
    }
    static EnLetras(n, apo) {                               ; apo: «un» en lugar de «uno» cuando sigue una palabra
        if !n
            return "cero"
        m := n // 1000000, k := Mod(n // 1000, 1000), u := Mod(n, 1000), s := ""
        if m
            s := m = 1 ? "un millón" : this.EnLetras(m, true) " millones"
        if k
            s .= (s = "" ? "" : " ") (k = 1 ? "mil" : this.Cien(k, true) " mil")
        if u
            s .= (s = "" ? "" : " ") this.Cien(u, apo)
        return s
    }
    static Cien(n, apo) {
        static U := StrSplit("uno dos tres cuatro cinco seis siete ocho nueve diez once doce trece catorce quince dieciséis diecisiete dieciocho diecinueve veinte veintiuno veintidós veintitrés veinticuatro veinticinco veintiséis veintisiete veintiocho veintinueve", " ")
        static D := StrSplit("- - treinta cuarenta cincuenta sesenta setenta ochenta noventa", " "), C := StrSplit("ciento doscientos trescientos cuatrocientos quinientos seiscientos setecientos ochocientos novecientos", " ")
        if (n = 100)
            return "cien"
        s := n > 100 ? C[n // 100] : "", r := Mod(n, 100)
        if r {
            z := r < 30 ? U[r] : D[r // 10] (Mod(r, 10) ? " y " U[Mod(r, 10)] : "")
            if (apo && Mod(r, 10) = 1 && r != 11)
                z := r = 21 ? "veintiún" : SubStr(z, 1, -1)
            s .= (s = "" ? "" : " ") z
        }
        return s
    }
    static Combi(v) {
        n := this.Ent(v, "n", "Total n", 0, 100000), r := this.Ent(v, "r", "Elegidos r", 0, 100000), q := (e) => this.Prueba(e)
        return [["Combinaciones (no importa el orden)", q(n " nCr " r), 1], ["Variaciones (importa el orden)", q(n " nPr " r), 1], ["Combinaciones con repetición", n ? q((n + r - 1) " nCr " r) : "-"], ["Variaciones con repetición", q(n "^" r)], ["Permutaciones de n", q(n "!")]]
    }
    static Prueba(e) {
        try return this.F(Motor.Calc(e))
        catch Error as er
            return er.Message
    }
    static Suces(v) {
        ti := v["t"], a := ti = 3 ? 1 : this.N(v, "a", "Primer término"), r := ti = 3 ? 1 : this.N(v, "r", "Razón"), n := this.Ent(v, "n", "Cantidad", 1, 1000), x := a, y := 1, su := 0, l := "", ult := a
        loop n {
            su := Motor.Fin(Motor.Sum(su, x)), ult := x
            if (A_Index <= 12)
                l .= (A_Index > 1 ? "  ·  " : "") this.F(x)
            if (ti = 1)
                x := Motor.Sum(x, r)
            else if (ti = 2)
                x := Motor.Mul(x, r)
            else
                t := Motor.Sum(x, y), x := y, y := t
        }
        return [["Término " n, this.F(ult), 1], ["Suma", this.F(su), 1], ["Primeros términos", l (n > 12 ? "  …" : "")]]
    }
    static McdM(v) {
        L := Motor.Lista(v["n"])
        if (L.Length < 2)
            Motor.Falla("Escribí al menos dos números")
        return [["Máximo común divisor", this.F(Motor.Fn("mcd", L)), 1], ["Mínimo común múltiplo", this.F(Motor.Fn("mcm", L)), 1]]
    }
    static Fracc(v) {
        x := this.N(v, "n", "Decimal o cuenta"), a := Abs(x)
        if (a > 1e9)
            Motor.Falla("Número demasiado grande")
        h1 := 1, h0 := 0, k1 := 0, k0 := 1, b := a + 0.0      ; fracciones continuas
        loop 40 {
            q := Floor(b), h := q * h1 + h0, k := q * k1 + k0
            if (k > 1000000)
                break
            h0 := h1, h1 := h, k0 := k1, k1 := k
            if (Abs(a - h / k) < 1e-13 * Max(1, a) || b = q)
                break
            b := 1 / (b - q)
        }
        g := x < 0 ? "-" : "", dif := Abs(a - h1 / k1)
        r := [["Fracción", g h1 " / " k1, 1]]
        if (h1 > k1 && k1 > 1)
            r.Push(["Número mixto", g (h1 // k1) "  y  " Mod(h1, k1) "/" k1, 1])
        r.Push(["Decimal", this.F(x)], ["Porcentaje", this.F(this.Pl(x * 100)) " %"], ["Exactitud", dif < 1e-12 * Max(1, a) ? "Exacta" : "Aproximada, error " Format("{:.1e}", dif)])
        return r
    }
    static Romano(v) {
        t := StrUpper(Trim(v["n"])), T1 := [[1000, "M"], [900, "CM"], [500, "D"], [400, "CD"], [100, "C"], [90, "XC"], [50, "L"], [40, "XL"], [10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]]
        aR(n) {
            s := ""
            for q in T1
                while (n >= q[1])
                    s .= q[2], n -= q[1]
            return s
        }
        if RegExMatch(t, "^[MDCLXVI]+$") {
            n := 0, r := t
            for q in T1
                while (SubStr(r, 1, StrLen(q[2])) = q[2])
                    n += q[1], r := SubStr(r, StrLen(q[2]) + 1)
            if (r != "" || aR(n) != t)
                Motor.Falla("Ese número romano está mal escrito")
            return [["En números", this.F(n), 1]]
        }
        return [["En romanos", aR(this.Ent(v, "n", "Número", 1, 3999)), 1]]
    }
    static Azar(v) {
        a := this.Ent(v, "a", "Desde", -1000000000, 1000000000), b := this.Ent(v, "b", "Hasta", -1000000000, 1000000000), n := this.Ent(v, "n", "Cantidad", 1, 100)
        if (a > b)
            Motor.Falla("«Desde» debe ser menor que «Hasta»")
        sin := v["r"] = 1
        if (sin && b - a + 1 < n)
            Motor.Falla("No alcanzan los números para no repetir")
        vis := Map(), L := []
        while (L.Length < n) {
            q := Random(a, b)
            if (sin && vis.Has(q))
                continue
            vis[q] := 1, L.Push(q)
        }
        r := [], ren := ""
        for q in L {
            ren .= (ren = "" ? "" : "    ") q
            if (Mod(A_Index, 8) = 0 || A_Index = n)
                r.Push([r.Length ? "" : "Números", ren, 1]), ren := ""
        }
        if (n > 1) {
            s := "", ren := ""
            for q in this.Orden(L) {
                ren .= (ren = "" ? "" : "    ") Integer(q)
                if (Mod(A_Index, 12) = 0 || A_Index = n)
                    r.Push([s = "" ? "Ordenados" : "", ren]), ren := "", s := 1
            }
        }
        return r
    }
}

; ══════════════════════════ ACTUALIZACIONES ═══════════════════════════
; Cada tanto (se elige en Ajustes) mira en GitHub cuál es el último release del programa. Solo avisa: instalar lo decide cada uno.
class Actualiza {
    static web := "https://esqueletonbxapp.netlify.app/", api := "https://api.github.com/repos/", gh := "https://github.com/", via := 1, clave := "", cada := "abrir", est := "", nueva := "", nov := "", arch := "", falla := "", cuando := "", h := 0, t0 := 0, manual := false
    static cadas := ["abrir", "hora", "dia", "semana", "nunca"], cadaT := ["Cada vez que lo abro", "Cada hora", "Una vez por día", "Una vez por semana", "Nunca"]
    static Repo => "EsqueletonBX/" RegExReplace(this.clave, "Modern[oa]$", "-$0")       ; Calculadora-Moderna, Bloc-Moderno, Grabadora-Moderna
    static Cfg => App.dir "\config.ini"
    static Temp => A_Temp "\" this.clave "-Instalador.exe"
    static Ini(clave, buscar := true) {
        this.clave := clave, this.cada := IniRead(this.Cfg, "actualizaciones", "cada", IniRead(this.Cfg, "actualizaciones", "sola", 1) = 0 ? "nunca" : "abrir"), this.cuando := IniRead(this.Cfg, "actualizaciones", "cuando", "")
        this.fMira := ObjBindMethod(this, "Mira"), v := IniRead(this.Cfg, "actualizaciones", "version", "")
        try FileDelete(this.Temp)                           ; el instalador de la actualización anterior
        if (v != App.version)
            this.Anota("version", App.version), v != "" && VerCompare(App.version, v) > 0 ? App.Aviso("Listo: se actualizó a la versión " App.version) : 0
        if !this.Cual
            this.cada := "abrir"
        if buscar
            SetTimer(ObjBindMethod(this, "Turno", true), -1200), SetTimer(ObjBindMethod(this, "Turno"), 3600000)
    }
    static Anota(k, v) {
        try DirCreate(App.dir), IniWrite(v, this.Cfg, "actualizaciones", k)
    }
    static Cual {                                           ; lugar de la opción elegida en la lista
        get {
            for k in this.cadas
                if (k = this.cada)
                    return A_Index
            return 0
        }
    }
    static Turno(abre := false) {                           ; ¿ya toca buscar?
        m := 99999
        if (this.cuando != "")                              ; vacía, AutoHotkey la toma como «ahora»
            try m := DateDiff(A_Now, this.cuando, "Minutes")
        if (abre && (p := IniRead(this.Cfg, "actualizaciones", "pendiente", "")) != "" && VerCompare(p, App.version) > 0)
            m := 99999                                      ; ya se había encontrado una y quedó sin instalar
        cada := Map("abrir", abre ? 0 : 1200, "hora", 55, "dia", 1200, "semana", 9900)
        if (this.cada != "nunca" && (m >= cada[this.cada] || m < 0) && !this.h)
            this.Busca()
    }
    static AlVolver() {                                     ; ya estaba abierto y se trajo adelante: cuenta como abrirlo
        if (this.cada = "abrir" && this.clave != "" && !this.h && (!this.t0 || A_TickCount - this.t0 >= 600000))
            this.Busca()                                    ; como mucho cada 10 minutos, para que GitHub no lo corte
    }
    static PonCada(i) => (this.cada := this.cadas[i], this.Anota("cada", this.cada), App.Refresca(), this.Turno())
    static DetCada => this.cada = "nunca" ? "Está apagado: podés buscarlas con el botón de arriba" : "Sin enviar datos tuyos. Solo avisa: vos elegís cuándo instalar"
    static Pide(via) {                                      ; 1: datos del release · 2: la página del último release, por si GitHub limita lo primero
        this.via := via
        try {
            this.h := ComObject("WinHttp.WinHttpRequest.5.1"), this.h.SetTimeouts(15000, 15000, 15000, 60000)
            this.h.Open("GET", via = 1 ? this.api this.Repo "/releases/latest" : this.gh this.Repo "/releases/latest", true)
            this.h.SetRequestHeader("User-Agent", this.clave "/" App.version), this.h.SetRequestHeader("Cache-Control", "no-cache")
            if (via = 1)
                this.h.SetRequestHeader("Accept", "application/vnd.github+json")
            this.h.Send(), this.t0 := A_TickCount, SetTimer(this.fMira, 200)
        } catch
            this.Mal("No se pudo conectar. Revisá internet")
        App.Refresca()
    }
    static Busca(manual := false, *) {
        if this.h
            return
        this.manual := manual, this.est := "busca", this.falla := "", this.Pide(1)
    }
    static Mal(t) {
        SetTimer(this.fMira, 0), this.h := 0, this.falla := t, this.est := this.nueva != "" ? "hay" : this.manual ? "falla" : "", App.Refresca()
        if (t != "" && this.manual && App.vista != "ajus")
            App.Aviso(t)
    }
    static Mira() {                                         ; espera sin trabar la ventana
        s := 0, t := ""
        try {
            this.h.WaitForResponse(0)
            try s := this.h.Status
        } catch
            return this.Mal("No se pudo conectar. Revisá internet")
        if (s = 200)
            try b := this.h.ResponseBody, t := Trim(StrGet(NumGet(ComObjValue(b), 8 + A_PtrSize, "ptr"), b.MaxIndex() + 1, "UTF-8"), " `t`r`n")
        if (!s || this.via = 1 && s = 200 && !(SubStr(t, -1) = "}" && InStr(t, '"body"'))) {      ; todavía no llegó, o llegó una parte
            if (A_TickCount - this.t0 > 25000)
                this.Mal(s ? "GitHub no trajo los datos esperados" : "Tardó demasiado. Probá de nuevo más tarde")
            return
        }
        SetTimer(this.fMira, 0), dir := ""
        try dir := this.h.Option[1]                         ; la dirección a la que llevó «latest» termina en el número de versión
        this.h := 0
        if (this.via = 1 && s = 200)
            return this.Lee(t)
        if (this.via = 1 && s != 404)
            return this.Pide(2)
        if (s = 200 && (RegExMatch(dir, "/releases/tag/([^/?#]*?(\d+(?:\.\d+)+))$", &v) || RegExMatch(t, "/\Q" this.Repo "\E/releases/tag/([^/?#`"&<> ]*?(\d+(?:\.\d+)+))[`"&]", &v)))
            return this.Compara(v[2], "", this.gh this.Repo "/releases/download/" v[1] "/" this.clave "-Instalador.exe")
        this.Mal(s = 404 || s = 200 ? "Todavía no hay versiones publicadas" : "GitHub no respondió bien (" s "). Probá más tarde")
    }
    static Lee(t) {
        if !RegExMatch(t, '"tag_name"\s*:\s*"[^"]*?(\d+(?:\.\d+)+)"', &v)
            return this.Mal("GitHub no trajo los datos esperados")
        u := RegExMatch(t, '"browser_download_url"\s*:\s*"([^"\\]+/' this.clave '-Instalador\.exe)"', &a) && InStr(a[1], this.gh this.Repo "/") = 1 ? a[1] : ""
        this.Compara(v[1], RegExMatch(t, '"body"\s*:\s*"((?:[^"\\]++|\\.)*+)"', &n) ? this.Renglon(n[1]) : "", u)
    }
    static Renglon(s) {                                     ; el primer renglón del texto del release, sin las marcas de formato
        for q in StrSplit(StrReplace(StrReplace(s, "\\", Chr(1)), "\r", "\n"), "\n") {
            while RegExMatch(q, "\\u([0-9a-fA-F]{4})", &u)
                q := StrReplace(q, u[0], Chr(Integer("0x" u[1])))
            q := StrReplace(StrReplace(StrReplace(q, '\"', '"'), "\/", "/"), Chr(1), "\")
            q := Trim(RegExReplace(RegExReplace(Trim(q), "^(?:#+|[-*•])\s+"), "\*\*|``"))
            if (q != "")
                return StrLen(q) > 100 ? RTrim(SubStr(q, 1, 99)) "…" : q
        }
        return ""
    }
    static Compara(v, nov, u) {
        this.cuando := A_Now, this.Anota("cuando", A_Now)
        if (u = "" || VerCompare(v, App.version) <= 0) {    ; sin instalador adjunto, todavía no está lista
            this.nueva := "", this.est := "dia", App.Refresca()
            return
        }
        this.Anota("pendiente", v), otra := this.nueva != v, this.nueva := v, this.nov := nov, this.arch := u, this.est := "hay", App.Refresca()
        if (!this.manual && otra)
            App.Aviso("Hay una versión nueva, la " v ". Tocá el botón de arriba para actualizar")
    }
    static Puesta => A_IsCompiled && InStr(A_ScriptFullPath, EnvGet("LOCALAPPDATA") "\Programs\") = 1
    static Instala(*) {
        if !this.Puesta {                                   ; se usa sin instalar: la baja de la página
            try Run(this.web)
            return
        }
        if (this.h || !App.PuedeCerrar())
            return
        this.manual := true, this.falla := "", this.est := "baja", this.h := 1, App.Refresca()
        SetTimer(() => this.Baja(), -50)                    ; primero que se vea «Descargando…»
    }
    static Baja() {
        try FileDelete(this.Temp)
        try Download("*0 " this.arch, this.Temp)      ; la ventana sigue respondiendo mientras baja
        catch
            return this.Mal("No se pudo descargar. Revisá internet")
        this.h := 0
        if !this.Sana(this.Temp) {
            try FileDelete(this.Temp)
            return this.Mal("La descarga llegó incompleta. Probá de nuevo más tarde")
        }
        if !App.PuedeCerrar()                               ; empezó a usarlo mientras bajaba
            return this.Mal("")
        try Run('"' this.Temp '" /silencioso /abrir')
        catch
            return this.Mal("Windows no dejó abrir el instalador")
        App.CierraYa()
    }
    static Sana(f) {                                        ; ¿es el instalador de esa versión, y está entero?
        try {
            b := FileRead(f, "RAW"), p := NumGet(b, 60, "uint"), n := NumGet(b, p + 6, "ushort"), s := p + 24 + NumGet(b, p + 20, "ushort"), fin := 0
            if (NumGet(b, 0, "ushort") != 0x5A4D || NumGet(b, p, "uint") != 0x4550)
                return false
            loop n
                fin := Max(fin, NumGet(b, s + (A_Index - 1) * 40 + 16, "uint") + NumGet(b, s + (A_Index - 1) * 40 + 20, "uint"))
            return b.Size >= fin && VerCompare(FileGetVersion(f), this.nueva ".0") = 0
        }
        return false
    }
    ; ── En la página de Ajustes ────────────────────────────────────────
    static Titulo => this.est = "hay" || this.est = "baja" ? "Versión " this.nueva " disponible" : this.est = "dia" ? "Tenés la última versión" : "Versión " App.version
    static Detalle {
        get {
            if (this.falla != "")
                return this.falla
            if (this.est = "hay")
                return this.nov != "" ? this.nov : "Tarda unos segundos y se vuelve a abrir sola"
            if (this.est = "baja")
                return "Cuando termine, se cierra y se vuelve a abrir ya actualizado"
            return this.cuando = "" ? "Todavía no se buscaron actualizaciones" : "Última búsqueda: " FormatTime(this.cuando, "dd/MM/yyyy HH:mm")
        }
    }
    ; botón arriba de la ventana, mientras haya una versión nueva. xd: borde derecho. Devuelve lo que ocupa
    static Arriba(xd, y, corto := false) {
        if (this.nueva = "" || App.vista = "ajus")
            return 0
        P := Tema.P, id := "act.p", oc := this.est = "baja", t := oc ? "Descargando…" : corto ? "Actualizar" : "Actualizar a la " this.nueva
        w := Ceil(Gfx.Mide(t, 13, "s")) + 24, x := xd - w
        App.Fondo(id, x, y, w, 26, 6, oc ? P.num : P.acento), Gfx.Texto(t, x, y - 1, w, 26, 13, oc ? P.texto3 : P.enAcento, 1, "s", true)
        App.Hit(id, x, y, w, 26, oc ? 0 : () => SetTimer(() => this.Instala(), -1))
        return w + 10
    }
    static Boton(x, y, w) {
        P := Tema.P, id := "act.b", hay := this.est = "hay", oc := this.h != 0
        t := this.est = "busca" ? "Buscando…" : this.est = "baja" ? "Descargando…" : hay ? "Actualizar ahora" : "Buscar actualizaciones"
        App.Fondo(id, x, y, w, 36, 6, hay ? P.acento : P.num), Gfx.Borde(x, y, w, 36, 6, P.borde), Gfx.Texto(t, x, y - 1, w, 36, 13.5, hay ? P.enAcento : oc ? P.texto3 : P.texto, 1, hay ? "s" : "n", true)
        App.Hit(id, x, y, w, 36, oc ? 0 : hay ? () => SetTimer(() => this.Instala(), -1) : () => this.Busca(true))
    }
}
; ══════════════════════════ DESPLAZAMIENTO SUAVE ══════════════════════
class Rueda {
    static meta := Map(), pos := Map(), puesto := Map(), anda := false, fn := 0, propio := false
    static tira := 0, fPre := 0                             ; tira: toda la página de Ajustes ya dibujada, a lo largo
    static Gira(k, d) {                                     ; k: lista o página · d: cuánto se mueve
        mx := App.lim[k].max, a := App.scr.Get(k, 0)
        if !App.animV {
            App.scr[k] := Max(0, Min(mx, a + d))
            if !this.Muestra(k)
                App.Refresca()
            return
        }
        if !this.meta.Has(k)
            App.scr[k] := a := Round(a * Gfx.esc) / Gfx.esc, this.meta[k] := a, this.pos[k] := a, this.puesto[k] := a
        this.meta[k] := Max(0, Min(mx, this.meta[k] + d))
        if this.anda
            return
        if !this.fn
            this.fn := ObjBindMethod(this, "Corre")
        this.anda := true, SetTimer(this.fn, -1)
    }
    static Ms() {
        static f := (DllCall("QueryPerformanceFrequency", "int64*", &q := 0), q)
        DllCall("QueryPerformanceCounter", "int64*", &t := 0)
        return t / f * 1000
    }
    static Corre() {                                        ; un paso por cada cuadro de la pantalla, hasta llegar
        Critical("Off")
        t := this.Ms() - 12, listo := true
        try while this.meta.Count {
            ah := this.Ms()
            if (App.sucio = "" || ah - t > 200)
                listo := this.Paso(Min(50, ah - t)), t := ah
            if listo
                try DllCall("dwmapi\DwmFlush")
            if (this.Ms() - ah < 4)                         ; sin composición de Windows no espera: se espera acá
                DllCall("Sleep", "uint", 7)
            Sleep(-1)                                       ; atiende la rueda, el mouse y el dibujo
        }
        this.meta.Clear(), this.anda := false, this.propio := true, App.Refresca(), this.propio := false
        if !this.fLibera
            this.fLibera := ObjBindMethod(this, "Libera")
        SetTimer(this.fLibera, -5000)                       ; cinco segundos sin deslizar: se tira la tira
    }
    static Paso(dt) {                                       ; devuelve si ya quedó en pantalla
        Critical
        cual := ""
        for k in this.meta.Clone() {
            if (!App.lim.Has(k) || App.scr.Get(k, 0) != this.puesto[k]) {      ; cambió de página, o se movió la barra con el mouse
                this.meta.Delete(k)
                continue
            }
            f := this.meta[k] - this.pos[k], mn := 1 / Gfx.esc, s := Max(mn, Abs(f) * (1 - Exp(-dt / 60)))      ; nunca menos de un píxel: así no se arrastra al llegar
            this.pos[k] := Abs(f) <= s ? this.meta[k] : this.pos[k] + (f > 0 ? s : -s)
            App.scr[k] := this.puesto[k] := Round(this.pos[k] * Gfx.esc) / Gfx.esc       ; en píxeles enteros, para que el texto no tiemble
            if (this.pos[k] = this.meta[k])
                this.meta.Delete(k)
            cual := k
        }
        r := cual = "" || this.meta.Count < 2 && this.Muestra(cual)
        if !r
            this.propio := true, App.Refresca(), this.propio := false
        Critical("Off")
        return r
    }
    ; ── Ajustes: la página se dibuja entera una vez, y al moverla solo se copia el pedazo que se ve ──
    static Vence() {                                        ; algo cambió: la próxima vez se vuelve a dibujar
        if this.propio
            return
        if (this.tira && App.vista != "ajus")
            this.Suelta(), SetTimer(ObjBindMethod(Gfx, "Recorta"), -1000)
        if this.tira
            this.tira.ok := false
        if (App.vista = "ajus" && this.tira) {              ; solo si se está usando: entrar a Ajustes no la arma
            if !this.fPre
                this.fPre := ObjBindMethod(this, "Antes")
            SetTimer(this.fPre, -150)
        }
    }
    ; la tira ocupa varios MB: si no se desliza por un rato, se tira y se devuelve la memoria
    static fLibera := 0
    static Libera() {
        if (this.anda || App.arrastre || !this.tira)
            return
        this.Suelta(), Gfx.Recorta()
    }
    static Antes() {                                        ; la prepara apenas hay un momento libre
        if (App.vista != "ajus" || App.arrastre)
            return
        if (App.sucio != "" || App.pintando)
            SetTimer(this.fPre, -150)
        else if this.Puede("ajus")
            this.Prepara()
    }
    static Puede(k) => k = "ajus" && App.vista = "ajus" && !App.pintando && !App.pop && !(App.HasOwnProp("dlg") && App.dlg) && App.avisoT = ""
        && Tema.material != "HyperGlass" && Gfx.g && App.escUsada = Gfx.esc && App.lim.Has(k) && App.lim[k].max > 0
    static Suelta() {
        if (t := this.tira)
            this.tira := 0, DllCall("gdiplus\GdipDeleteGraphics", "ptr", t.g), DllCall("gdiplus\GdipDisposeImage", "ptr", t.bmp), DllCall("SelectObject", "ptr", t.hdc, "ptr", t.viejo), DllCall("DeleteObject", "ptr", t.hbm), DllCall("DeleteDC", "ptr", t.hdc)
    }
    static Prepara() {
        Critical
        L := App.lim["ajus"], e := Gfx.esc, w := Gfx.w, alto := Gfx.h + Ceil(L.max * e) + 1
        if ((t := this.tira) && t.ok && t.w = w && t.esc = e && t.y = L.y && t.max = L.max && t.x = L.x)
            return true
        if (w * alto > 30000000 || App.pintando)
            return false
        P := ["g", "hdc", "hbm", "viejo", "bmp", "w", "h"], g0 := {}, t := this.tira
        for n in P
            g0.%n% := Gfx.%n%
        if (t && (t.w != w || t.h != alto || t.esc != e))
            this.Suelta(), t := 0
        l0 := App.lim, s0 := App.scr["ajus"], so := App.sobre, an := App.anim, sg := App.sigue, h0 := App.hitsN, c0 := App.clips, z0 := App.HasOwnProp("zona") ? App.zona : 0, l1 := App.lim.Clone(), ap := App.HasOwnProp("pildora") ? [App.altoPrev, App.pildora] : 0
        l1["ajus"] := {x: L.x, y: L.y, w: L.w, h: L.h, max: 0}
        App.pintando := true                                ; un dibujo que llegue mientras tanto espera su turno
        try {
            if t {
                for n in P
                    Gfx.%n% := t.%n%
            } else
                Gfx.g := 0, Gfx.Lienzo(w, alto)
            App.lim := l1, App.scr["ajus"] := 0, App.sobre := "", App.anim := Map()
            App.Pinta(w / e, alto / e, [L.x, L.y, L.w, alto / e - L.y])
            DllCall("gdiplus\GdipFlush", "ptr", Gfx.g, "int", 1), DllCall("GdiFlush")
            t := {ok: true, esc: e, x: L.x, y: L.y, max: L.max}
            for n in P
                t.%n% := Gfx.%n%
            this.tira := t
        } finally {
            for n in P
                Gfx.%n% := g0.%n%
            App.lim := l0, App.scr["ajus"] := s0, App.sobre := so, App.anim := an, App.sigue := sg, App.hitsN := h0, App.clips := c0, App.zona := z0, App.pintando := false
            if ap
                App.altoPrev := ap[1], App.pildora := ap[2]
            if App.repinta                                  ; llegó un pedido de dibujo mientras tanto
                App.repinta := false, this.propio := true, App.Refresca(), this.propio := false
        }
        return true
    }
    static Muestra(k) {                                     ; copia a la ventana el pedazo que corresponde
        if (!this.Puede(k) || App.sucio != "" || !this.Prepara())
            return false
        Critical
        t := this.tira, L := App.lim[k], e := Gfx.esc, sc := Round(App.scr[k] * e)
        x := Ceil((L.x + 12) * e), y := Round(L.y * e), w := Round((L.x + L.w) * e) - x, h := Round((L.y + L.h) * e) - y
        DllCall("gdiplus\GdipFlush", "ptr", Gfx.g, "int", 1)
        DllCall("BitBlt", "ptr", Gfx.hdc, "int", x, "int", y, "int", w, "int", h, "ptr", t.hdc, "int", x, "int", y + sc, "uint", 0xCC0020)
        DllCall("GdiFlush")
        al := Max(24, L.h * L.h / (L.h + L.max)), an := App.presion = "barra." k || App.sobre = "barra." k ? 6 : 3
        Gfx.Caja(L.x + L.w - 4 - an, L.y + 3 + (L.h - 6 - al) * App.scr[k] / L.max, an, al, an / 2, Tema.P.texto3)
        DllCall("gdiplus\GdipFlush", "ptr", Gfx.g, "int", 1), DllCall("GdiFlush")
        this.Botones(L, App.scr[k])
        dc := DllCall("GetDC", "ptr", App.hwnd, "ptr"), de := Tema.falso ? Papel.Junta(x, y, w, h) : Gfx.hdc
        DllCall("BitBlt", "ptr", dc, "int", x, "int", y, "int", w, "int", h, "ptr", de, "int", x, "int", y, "uint", 0xCC0020)
        DllCall("ReleaseDC", "ptr", App.hwnd, "ptr", dc)
        if !this.fLibera                                    ; también al arrastrar la barra: si después no se usa, se tira
            this.fLibera := ObjBindMethod(this, "Libera")
        SetTimer(this.fLibera, -5000)
        return true
    }
    static Botones(L, s) {                                  ; los botones se corren junto con el dibujo
        d := s - (L.HasOwnProp("va") ? L.va : L.s0), L.va := s
        if !d
            return
        q := []
        for z in App.hits {
            if (z.x >= L.x + 18 && z.x + z.w <= L.x + L.w - 14 && z.y >= L.y && z.y < L.y + L.h) {
                b := Min(L.y + L.h, z.y + z.h - d), z.y := Max(L.y, z.y - d), z.h := b - z.y
                if (z.h <= 0) {
                    App.rects.Delete(z.id)
                    continue
                }
                App.rects[z.id] := [z.x, z.y, z.w, z.h]
            }
            q.Push(z)
        }
        App.hits := q
    }
}
; ══════════════════════════ APLICACIÓN ════════════════════════════════
class App {
    static nombre := "Calculadora", version := "2.4.0", dir := A_AppData "\CalculadoraFluent"
    static vistas := [["basica", "Básica", "calc"], ["cient", "Científica", "sci"], ["prog", "Programador", "prog"], ["graf", "Gráficas", "graf"]
        , ["conv", "Conversor", "conv"], ["mon", "Monedas", "mon"], ["ecu", "Ecuaciones", "ecu"], ["mat", "Matrices", "mat"], ["est", "Estadística", "est"]
        , ["fin", "Finanzas", "fin"], ["fecha", "Fechas", "fecha"], ["num", "Números", "num"], ["geo", "Geometría", "geo"], ["fis", "Física y hogar", "fis"], ["info", "Informática", "info"]]
    static vista := "basica", ed := Ed("", true), pe := Ed("", true), eds := Map(), sel := Map(), tab := Map()
    static foco := "", hits := [], clips := [], sobre := "", presion := "", anim := Map(), scr := Map(), lim := Map()
    static justo := false, justoV := 0, previa := "", repite := "", error := "", vivoK := "", vivoV := ""
    static progJusto := false, progVal := 0, progErr := "", progK := ""
    static segunda := false, hiper := false, mem := 0, hayMem := false, hist := [], histOn := true, lateral := true
    static pop := 0, avisoT := "", parpadeo := true, fijada := false, guardaH := true, activa := true
    static arrastre := 0, tPrev := 0, pildora := -1, ver := 0, cache := Map(), lin := 0, cursorI := false
    static gv := {cx: 0, cy: 0, u: 0}, gCache := Map(), gMouse := 0, hwnd := 0, azarN := 0, maxi := false

    ; ── Arranque ───────────────────────────────────────────────────────
    static Start() {
        try DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr")
        OnError(ObjBindMethod(this, "Fallo")), Motor.Init(), this.Lee(), Gfx.Init()
        this.gui := Gui("+Caption +Resize +MinimizeBox +MaximizeBox -DPIScale", Tr(this.nombre))
        this.gui.BackColor := "000000", this.hwnd := this.gui.Hwnd
        dpi := 0
        try dpi := DllCall("GetDpiForWindow", "ptr", this.hwnd, "uint")
        this.dpi := dpi ? dpi : A_ScreenDPI, Gfx.esc := this.dpi / 96 * this.escala / 100
        for par in [[0x0F, "MPinta"], [0x14, "MBorra"], [0x83, "MCalcula"], [0x84, "MZona"], [0x86, "MActivaNC"], [0x24, "MLimites"], [0x46, "MUbica"], [0x47, "MPosCambiada"], [0x85, "MSinMarco"], [0xAE, "MSinMarco"], [0xAF, "MSinMarco"], [0x112, "MSistema"], [0x03, "MMovida"], [0x05, "MTam"], [0x06, "MActiva"]
            , [0x200, "MMueve"], [0x2A3, "MSale"], [0x2A2, "MSale"], [0x201, "MBaja"], [0x203, "MBaja"], [0x202, "MSube"], [0x204, "MDer"], [0x20A, "MRueda"]
            , [0xA0, "MNcMueve"], [0xA1, "MNcBaja"], [0xA2, "MNcSube"], [0xA3, "MNcBaja"], [0x100, "MTecla"], [0x104, "MTecla"], [0x102, "MLetra"]
            , [0x20, "MCursor"], [0x0C, "MSinRepinte"], [0x80, "MSinRepinte"], [0x2E0, "MDpi"], [0x1A, "MCambio"], [0x215, "MSuelta"]]
            OnMessage(par[1], ObjBindMethod(this, par[2]), 3)
        this.Cubre(true)                                     ; antes del primer cálculo y del material
        this.gui.OnEvent("Close", (*) => ExitApp())
        OnExit(ObjBindMethod(this, "AlSalir"))
        Tema.Aplica(this.hwnd), this.Icono()
        if this.fijada
            WinSetAlwaysOnTop(1, this.hwnd)
        A_IconTip := this.nombre, this.PonAtajo(), Moneda.Lee()
        this.FocoInicial()
        this.fAcr := ObjBindMethod(this, "RevisaAcrilico")
        this.gui.Show("Hide")
        MonitorGetWorkArea(, &ml, &mt, &mr, &mb), w := Min(this.anchoIni, mr - ml), h := Min(this.altoIni, mb - mt)
        DllCall("SetWindowPos", "ptr", this.hwnd, "ptr", 0, "int", ml + (mr - ml - w) // 2, "int", mt + (mb - mt - h) // 2, "int", w, "int", h, "uint", 0x34)
        this.fCuadro := ObjBindMethod(this, "Refresca"), this.fAnima := ObjBindMethod(this, "Anima"), this.fAviso := ObjBindMethod(this, "FinAviso")
        this.eligeV := this.idioma = ""
        this.Presenta(), DllCall("SetForegroundWindow", "ptr", this.hwnd)
        if (this.vista = "mon")
            Moneda.Entra()
        SetTimer(ObjBindMethod(this, "Late"), 530), SetTimer(this.fAcr, -900), Actualiza.Ini("CalculadoraModerna")
    }
    static idioma := "", eligeV := false
    static Cubre(si) {                                       ; DWMWA_CLOAK
        try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", this.hwnd, "uint", 13, "int*", si ? 1 : 0, "uint", 4)
    }
    static PintaIdioma(W, H) {                              ; el cartel de la primera vez, en los dos idiomas
        P := Tema.P, an := Min(460, W - 40), al := 196, x := (W - an) / 2, y := Max(20, (H - al) / 2 - 20)
        Gfx.Caja(0, 0, W, H, 0, P.oscuro ? 0x78000000 : 0x40000000), this.Hit("idi.fondo", 0, 0, W, H)
        loop 6
            Gfx.Caja(x - A_Index, y - A_Index + 3, an + A_Index * 2, al + A_Index * 2, 8 + A_Index, 0x0C000000)
        Gfx.Caja(x, y, an, al, 8, P.tarjeta), Gfx.Borde(x, y, an, al, 8, P.borde)
        Gfx.TextoC("Idioma · Language", x + 24, y + 18, an - 48, 30, 18, P.texto, 0, "s")
        Gfx.TextoC("Elegí el idioma del programa. Lo podés cambiar en Ajustes.", x + 24, y + 58, an - 48, 20, 13, P.texto2, 0, "n", true)
        Gfx.TextoC("Choose the language for the app. You can change it in Settings.", x + 24, y + 80, an - 48, 20, 13, P.texto2, 0, "n", true)
        bw := (an - 60) / 2, by := y + al - 58
        for i in (Lengua.Sistema() = "en" ? [2, 1] : [1, 2]) {   ; el de Windows va primero, resaltado
            bx := x + 24 + (A_Index - 1) * (bw + 12), id := "idi" i, pr := A_Index = 1
            this.Fondo(id, bx, by, bw, 36, 6, pr ? P.acento : P.num)
            Gfx.TextoC(Lengua.nombres[i], bx, by, bw, 36, 13.5, pr ? P.enAcento : P.texto, 1, pr ? "s" : "n")
            this.Hit(id, bx, by, bw, 36, ObjBindMethod(this, "PonIdioma", i))
        }
    }
    static PonIdioma(i, *) {
        this.eligeV := false, this.idioma := Lengua.codigos[i], Lengua.Pon(this.idioma), this.Guarda(), WinSetTitle(Tr(this.nombre), this.hwnd), this.Refresca()
    }
    static PuedeCerrar() => true
    static CierraYa() => ExitApp()
    static Icono() {
        ac := Tema.P.acento & 0xFFFFFF, h1 := Gfx.CreaHIcon(32, ac), h2 := Gfx.CreaHIcon(16, ac)
        SendMessage(0x80, 1, h1, , this.hwnd), SendMessage(0x80, 0, h2, , this.hwnd)
        try TraySetIcon("HICON:*" h1)
    }
    static Lee() {
        f := this.dir "\config.ini"
        L := (k, d) => IniRead(f, "general", k, d)
        this.idioma := L("idioma", ""), Lengua.Pon(this.idioma = "" ? Lengua.Sistema() : this.idioma)   ; vacío: todavía no lo eligió
        Tema.material := L("material", "Acrílico"), Tema.modo := L("modo", "Sistema"), Tema.acento := L("acento", "Sistema")
        ok := false
        for m in Tema.materiales
            ok := ok || m = Tema.material
        if !ok
            Tema.material := "Acrílico"
        if (Tema.acento != "Sistema" && !Tema.colores.Has(Tema.acento))
            Tema.acento := "Sistema"
        Motor.coma := L("coma", Lengua.lang = "en" ? 0 : 1) = 1, Motor.miles := L("miles", 1) = 1, Motor.ang := L("angulo", "DEG")
        q := L("decimales", "Auto"), Motor.dec := q = "Auto" ? q : Integer(q)
        this.fijada := L("siempre", 0) = 1, this.guardaH := L("historial", 1) = 1, this.histOn := L("panelhist", 1) = 1, this.lateral := L("lateral", 1) = 1
        Tema.motor := L("motor", "Automático"), Tema.falla := L("acrilicogris", 0) = 1, Tema.intens := L("intensidad", "Normal"), Tema.tono := L("tono", "") = "Grafito" ? "Grafito" : "Predeterminado"
        Gfx.letra := L("letra", "Nítido"), Tema.LeeVidrio(L)
        Moneda.sola := L("monedas", 1) = 1, Moneda.de := Moneda.Lugar(L("monedade", "blue"), 4), Moneda.a := Moneda.Lugar(L("monedaa", "ARS"), 1)
        this.animV := L("animaciones", 1) = 1, this.escala := Max(90, Min(125, Integer(L("zoom", 100)))), this.autoCopia := L("autocopia", 0) = 1
        this.abrir := L("abrir", "basica"), this.abrir := this.abrir = "" ? "basica" : this.abrir, this.atajo := L("atajo", 0) = 1
        try this.inicioW := RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Run", "CalculadoraFluent", "") != ""
        v := this.abrir != "ultima" ? this.abrir : L("vista", "basica")
        for q in this.vistas
            if (q[1] = v)
                this.vista := v
        this.anchoIni := Max(700, Min(A_ScreenWidth, Integer(L("ancho", Round(1040 * A_ScreenDPI / 96)))))
        this.altoIni := Max(600, Min(A_ScreenHeight - 40, Integer(L("alto", Round(700 * A_ScreenDPI / 96)))))
        if (this.guardaH && FileExist(this.dir "\historial.txt"))
            loop parse FileRead(this.dir "\historial.txt", "UTF-8"), "`n", "`r" {
                q := StrSplit(A_LoopField, "`t")
                try if (q.Length = 2)
                    this.hist.Push({e: q[1], v: InStr(q[2], ".") || InStr(q[2], "e") ? Float(q[2]) : Integer(q[2])})
            }
    }
    static AlSalir(*) {
        if this.hwnd                                        ; al cerrar desaparece en el acto, sin pasar por blanco
            this.Cubre(true), DllCall("ShowWindow", "ptr", this.hwnd, "int", 0)
        this.Guarda()
    }
    static Guarda(*) {
        try {
            DirCreate(this.dir)
            f := this.dir "\config.ini"
            if !FileExist(f)
                FileAppend("", f, "UTF-16")
            datos := Map("idioma", this.idioma, "material", Tema.material, "modo", Tema.modo, "acento", Tema.acento, "coma", Motor.coma, "miles", Motor.miles, "angulo", Motor.ang
                , "decimales", Motor.dec, "siempre", this.fijada, "historial", this.guardaH, "panelhist", this.histOn, "lateral", this.lateral, "vista", this.vista
                , "motor", Tema.motor, "acrilicogris", Tema.falla, "intensidad", Tema.intens, "tono", Tema.tono, "animaciones", this.animV, "zoom", this.escala, "autocopia", this.autoCopia, "abrir", this.abrir, "atajo", this.atajo, "monedas", Moneda.sola, "monedade", Moneda.cod[Moneda.de], "monedaa", Moneda.cod[Moneda.a], "letra", Gfx.letra)
            if (!this.maxi && this.hwnd && !WinGetMinMax(this.hwnd)) {
                WinGetPos(, , &w, &h, this.hwnd)
                datos["ancho"] := w, datos["alto"] := h
            }
            Tema.GuardaVidrio(datos)
            for k, v in datos
                IniWrite(v, f, "general", k)
            t := ""
            if this.guardaH
                for q in this.hist
                    if (A_Index > this.hist.Length - 200)
                        t .= q.e "`t" (q.v is Float ? Format("{:.17g}", q.v) (q.v = Floor(q.v) && !InStr(Format("{:.17g}", q.v), "e") ? ".0" : "") : q.v) "`n"
            a := FileOpen(this.dir "\historial.txt", "w", "UTF-8"), a.Write(t), a.Close()
        }
    }

    ; ── Mensajes de Windows ────────────────────────────────────────────
    static Mia(h) => h = this.hwnd
    ; El dibujo en memoria no necesita un DC de pantalla. Al abrir se prepara
    ; antes de hacer visible la ventana. WM_PAINT también usa esta misma rutina.
    static Renderiza(pw, ph) {
        if (!Gfx.g || Gfx.w != pw || Gfx.h != ph || this.escUsada != Gfx.esc)
            Gfx.Lienzo(pw, ph), this.escUsada := Gfx.esc, this.sucio := "todo"
        z := this.sucio, this.sucio := "", k := Gfx.esc
        if (z = "lectura")
            this.Lectura()
        else if (z != "") {
            ah := A_TickCount, this.dt := Min(40, ah - this.tPrev), this.tPrev := ah, this.animando := this.sigue := false
            if z is Array {
                for q in z
                    this.Pinta(pw / k, ph / k, [q[1], q[2], q[3] - q[1], q[4] - q[2]])
            } else
                this.Pinta(pw / k, ph / k)
            for id, v in this.anim
                if (this.sobre == id ? v < 1 : true)
                    this.animando := true
            if this.sigue
                SetTimer(this.fCuadro, -10)
            else if this.animando
                SetTimer(this.fAnima, -10)
        }
        DllCall("gdiplus\GdipFlush", "ptr", Gfx.g, "int", 1)
        DllCall("GdiFlush")
    }
    static MPinta(w, l, m, h) {
        if !this.Mia(h)
            return
        Critical
        if (DllCall("IsIconic", "ptr", h) || !DllCall("IsWindowVisible", "ptr", h)) {
            ; Conserva la última imagen real aunque Windows informe un tamaño de ícono.
            DllCall("ValidateRect", "ptr", h, "ptr", 0)
            return 0
        }
        if this.pintando {
            DllCall("ValidateRect", "ptr", h, "ptr", 0), this.repinta := true
            return 0
        }
        this.Medida(&pw, &ph)
        if (!Gfx.g || Gfx.w != pw || Gfx.h != ph || this.escUsada != Gfx.esc)
            this.sucio := "todo"
        if (this.sucio = "todo")
            DllCall("InvalidateRect", "ptr", h, "ptr", 0, "int", 0)
        this.pintando := true, this.repinta := false
        ps := Buffer(80, 0), dc := DllCall("BeginPaint", "ptr", h, "ptr", ps, "ptr")
        try {
            i := A_PtrSize + 4                              ; PAINTSTRUCT.rcPaint
            x := NumGet(ps, i, "int"), y := NumGet(ps, i + 4, "int")
            an := NumGet(ps, i + 8, "int") - x, al := NumGet(ps, i + 12, "int") - y
            if (dc && pw > 0 && ph > 0 && an > 0 && al > 0) {
                this.Renderiza(pw, ph)
                ; Una transición rápida puede interrumpir hasta un hilo crítico.
                this.Medida(&actualW, &actualH)
                if (actualW != pw || actualH != ph || this.escUsada != Gfx.esc)
                    this.repinta := true
                else if !this.minimizada {
                    de := Tema.falso ? Papel.Junta(x, y, an, al) : Gfx.hdc
                    DllCall("BitBlt", "ptr", dc, "int", x, "int", y, "int", an, "int", al, "ptr", de, "int", x, "int", y, "uint", 0xCC0020)
                    DllCall("GdiFlush")
                }
            }
        } finally {
            DllCall("EndPaint", "ptr", h, "ptr", ps)
            this.pintando := false
        }
        if (!this.minimizada && (this.repinta || this.sucio != ""))
            this.Refresca()
        return 0
    }
    static dt := 16, sigue := false, limV := Map(), nCuentas := 0, escUsada := 0, pintando := false, repinta := false, hitsN := []
    static Medida(&w, &h) {
        r := Buffer(16, 0), DllCall("GetClientRect", "ptr", this.hwnd, "ptr", r)
        w := NumGet(r, 8, "int"), h := NumGet(r, 12, "int")
    }
    static sucio := "todo", rects := Map(), animando := false
    static Refresca() {
        Rueda.Vence(), this.sucio := "todo", DllCall("InvalidateRect", "ptr", this.hwnd, "ptr", 0, "int", 0)
    }
    static RefrescaIds(ids*) {                              ; redibuja solo los elementos indicados
        if (this.sucio = "todo")
            return
        z := this.sucio is Array ? this.sucio : [], k := Gfx.esc
        if (this.sucio = "lectura")
            ids.Push("graf")
        for id in ids {
            if !this.rects.Has(id)
                continue
            r := this.rects[id], n := [r[1] - 3, r[2] - 3, r[1] + r[3] + 3, r[2] + r[4] + 3], i := z.Length
            b := Buffer(16), NumPut("int", Floor(n[1] * k), "int", Floor(n[2] * k), "int", Ceil(n[3] * k), "int", Ceil(n[4] * k), b)
            DllCall("InvalidateRect", "ptr", this.hwnd, "ptr", b, "int", 0)
            while i > 0 {                                   ; junta las zonas que se tocan; las lejanas van por separado
                q := z[i], u := [Min(n[1], q[1]), Min(n[2], q[2]), Max(n[3], q[3]), Max(n[4], q[4])]
                if (z.Length > 4 || (u[3] - u[1]) * (u[4] - u[2]) <= 1.25 * ((n[3] - n[1]) * (n[4] - n[2]) + (q[3] - q[1]) * (q[4] - q[2])))
                    n := u, z.RemoveAt(i), i := z.Length
                else
                    i--
            }
            z.Push(n)
        }
        if z.Length
            this.sucio := z
    }
    ; en la calculadora casi todo lo que se escribe cambia solo la pantalla: evita redibujar la ventana entera
    static Firma() {
        s := ""
        for v in [this.vista, this.nCuentas, this.segunda, this.hiper, Motor.ang, this.hayMem, this.histOn, this.lateral, this.fijada, this.ver, this.avisoT, this.scr.Get("hist", 0), this.hist.Length, this.pop ? 1 : 0]
            s .= v "|"
        return s
    }
    static Termina(f, id := "") {
        if (this.EsCalc && !this.pop && f == this.Firma())
            this.RefrescaIds("zpant", id)
        else
            this.Refresca()
    }
    static RefrescaLectura() {                              ; solo la línea y los valores bajo el mouse
        if (!this.fotoOk || this.avisoT != "" || (this.sucio is Array || this.sucio = "todo"))
            return this.RefrescaIds("graf")
        r := this.gr, b := Buffer(16), k := Gfx.esc, this.sucio := "lectura"
        NumPut("int", Floor(r.x * k), "int", Floor(r.y * k), "int", Ceil((r.x + r.w) * k), "int", Ceil((r.y + r.h) * k), b)
        DllCall("InvalidateRect", "ptr", this.hwnd, "ptr", b, "int", 0)
    }
    static fotoOk := false, fotoDc := 0, fotoBm := 0, fotoW := 0, fotoH := 0, gNodos := [], gParse := Map(), gr := {x: 0, y: 0, w: 1, h: 1}
    static Anima() => this.RefrescaIds(this.sobre, this.anim*)
    static MCalcula(w, l, m, h) {
        if !this.Mia(h)
            return
        ; En ambos formatos de WM_NCCALCSIZE el primer campo es el RECT propuesto.
        ; Windows puede dejar el marco invisible por fuera del monitor. Solo
        ; recortamos el cliente, sin mover la ventana al terminar la animación.
        if (l && DllCall("IsZoomed", "ptr", h) && !DllCall("IsIconic", "ptr", h)) {
            mon := DllCall("MonitorFromRect", "ptr", l, "uint", 2, "ptr")
            mi := Buffer(40, 0), NumPut("uint", 40, mi)
            if (mon && DllCall("GetMonitorInfoW", "ptr", mon, "ptr", mi)) {
                iz := NumGet(mi, 20, "int"), ar := NumGet(mi, 24, "int")
                de := NumGet(mi, 28, "int"), ab := NumGet(mi, 32, "int")
                if (iz = NumGet(mi, 4, "int") && ar = NumGet(mi, 8, "int") && de = NumGet(mi, 12, "int") && ab = NumGet(mi, 16, "int"))
                    ab -= 1                                 ; deja acceso a la barra oculta
                iz := Max(iz, NumGet(l, 0, "int")), ar := Max(ar, NumGet(l, 4, "int"))
                de := Min(de, NumGet(l, 8, "int")), ab := Min(ab, NumGet(l, 12, "int"))
                if (de > iz && ab > ar)
                    NumPut("int", iz, "int", ar, "int", de, "int", ab, l)
            }
        }
        return 0
    }
    static XY(l) => [(l << 48 >> 48) / Gfx.esc, (l << 32 >> 48) / Gfx.esc]
    static XYp(l) {
        b := Buffer(8), NumPut("int", l << 48 >> 48, "int", l << 32 >> 48, b)
        DllCall("ScreenToClient", "ptr", this.hwnd, "ptr", b)
        return [NumGet(b, 0, "int") / Gfx.esc, NumGet(b, 4, "int") / Gfx.esc]
    }
    static MZona(w, l, m, h) {
        if !this.Mia(h)
            return
        p := this.XYp(l), this.Medida(&pw, &ph), W1 := pw / Gfx.esc, H1 := ph / Gfx.esc
        if !DllCall("IsZoomed", "ptr", h) {
            b := 6, z := (p[2] < b ? 3 : p[2] >= H1 - b ? 6 : 0) + (p[1] < b ? 1 : p[1] >= W1 - b ? 2 : 0)
            if z
                return [10, 11, 12, 13, 14, 15, 16, 17][z]
        }
        q := this.Busca(p[1], p[2])
        if (q && q.id = "w.max")
            return 9                                        ; muestra los diseños de acople de Windows 11
        return p[2] < 40 && !q ? 2 : 1
    }
    static MActivaNC(w, l, m, h) {                          ; el material no se apaga al perder el foco
        if !this.Mia(h)
            return
        ; Al recuperar el foco, Windows aprovecha este aviso para dibujar su barra de título
        ; clásica encima. Se responde con la ventana "oculta" para él, así no dibuja nada.
        e := DllCall("GetWindowLongPtrW", "ptr", h, "int", -16, "ptr")
        if (e & 0x10000000)
            DllCall("SetWindowLongPtrW", "ptr", h, "int", -16, "ptr", e & ~0x10000000)
        r := DllCall("DefWindowProcW", "ptr", h, "uint", 0x86, "ptr", 1, "ptr", -1, "ptr")
        if (e & 0x10000000)
            DllCall("SetWindowLongPtrW", "ptr", h, "int", -16, "ptr", e)
        return r
    }
    static MSinMarco(w, l, m, h) {
        if this.Mia(h)
            return 0
    }
    static MLimites(w, l, m, h) {                           ; tamaño mínimo, y maximizada sin tapar la barra de tareas
        if !this.Mia(h)
            return
        mi := Buffer(40, 0), NumPut("uint", 40, mi)
        DllCall("GetMonitorInfoW", "ptr", DllCall("MonitorFromWindow", "ptr", h, "uint", 2, "ptr"), "ptr", mi)
        q := []
        loop 8
            q.Push(NumGet(mi, A_Index * 4, "int"))          ; 1-4: monitor completo · 5-8: área de trabajo
        bt := q[8] - q[6] = q[4] - q[2] && q[7] - q[5] = q[3] - q[1]      ; barra de tareas oculta: deja 1 px para poder llamarla
        NumPut("int", q[7] - q[5], "int", q[8] - q[6] - bt, "int", q[5] - q[1], "int", q[6] - q[2], l, 8)
        NumPut("int", Min(q[7] - q[5], Round(700 * Gfx.esc)), "int", Min(q[8] - q[6], Round(600 * Gfx.esc)), l, 24)
        return 0
    }
    static MUbica(w, l, m, h) {
        if (this.Mia(h) && this.minimizada && !this.tapaVuelta && !this.abriendo
            && !(NumGet(l, 2 * A_PtrSize + 16, "uint") & 1) && NumGet(l, 2 * A_PtrSize, "int") > -30000)
            this.TaparVuelta()                               ; vuelve de minimizada: tapada hasta tener su imagen
        if (!this.Mia(h) || !Tema.falso || !Gfx.g || this.abriendo || this.minimizada)
            return
        i := 2 * A_PtrSize                                  ; WINDOWPOS.x
        if !(NumGet(l, i + 16, "uint") & 2)
            this.Adelanta(NumGet(l, i, "int"), NumGet(l, i + 4, "int"))
    }
    static MActiva(w, l, m, h) {
        if this.Mia(h)
            this.activa := (w & 0xFFFF) != 0, this.pop := this.activa ? this.pop : 0, this.Refresca()
    }
    static MTam(w, l, m, h) {
        if !this.Mia(h)
            return
        if (w = 1) {                                        ; SIZE_MINIMIZED
            this.minimizada := true, this.copiaCompleta := false
            if (this.Vela() && Gfx.g && !this.pintando) {   ; la imagen de vuelta ya sale con el fondo liso
                this.pintando := true
                try
                    this.Renderiza(Gfx.w, Gfx.h)
                finally
                    this.pintando := false
            }
            return
        }
        if (w != 0 && w != 2)
            return
        transicion := this.minimizada || (this.maxi != (w = 2))
        this.minimizada := false, this.maxi := w = 2, this.pop := 0
        this.Refresca()
        if (transicion && !this.abriendo && !this.pintando && DllCall("IsWindowVisible", "ptr", h))
            this.PresentaYa()
        if this.tapaVuelta
            this.TerminaVuelta()
        if (Tema.velo && !this.abriendo)
            this.DesvelaLuego()
    }
    static MDpi(w, l, m, h) {
        if !this.Mia(h)
            return
        this.dpi := w & 0xFFFF, Gfx.esc := this.dpi / 96 * this.escala / 100
        DllCall("SetWindowPos", "ptr", h, "ptr", 0, "int", x := NumGet(l, 0, "int"), "int", y := NumGet(l, 4, "int"), "int", NumGet(l, 8, "int") - x, "int", NumGet(l, 12, "int") - y, "uint", 0x14)
        return 0
    }
    ; Si Windows reemplazó el acrílico por un gris liso, todos los puntos vacíos tienen exactamente el mismo color
    static RevisaAcrilico() {
        if (Tema.motor != "Automático" || Tema.material != "Acrílico" || Tema.falso || Tema.opaco || this.pop || !this.activa || !WinActive(this.hwnd) || !Gfx.g)
            return
        dc := DllCall("GetDC", "ptr", 0, "ptr"), c := "", igual := true, b := Buffer(8), alto := Gfx.h / Gfx.esc
        loop 16 {
            NumPut("int", Round((10 + Mod(A_Index - 1, 4) * 11) * Gfx.esc), "int", Round((alto - 66 - (A_Index - 1) // 4 * 3) * Gfx.esc), b)
            DllCall("ClientToScreen", "ptr", this.hwnd, "ptr", b)
            q := DllCall("GetPixel", "ptr", dc, "int", NumGet(b, 0, "int"), "int", NumGet(b, 4, "int"), "uint")
            if (c != "" && q != c)
                igual := false
            c := q
        }
        DllCall("ReleaseDC", "ptr", 0, "ptr", dc)
        if igual
            Tema.falla := true, this.AplicaTema()
    }
    static MCambio(w, l, m, h) {
        if (this.Mia(h) && w = 0x14)                        ; cambió el fondo de pantalla
            Papel.clave := "", SetTimer(this.fCuadro, -1500)
        if (this.Mia(h) && (Tema.modo = "Sistema" || Tema.acento = "Sistema"))
            SetTimer(ObjBindMethod(this, "AplicaTema"), -300)
    }
    static AplicaTema() {
        Tema.Aplica(this.hwnd), this.Icono(), this.Refresca(), SetTimer(this.fAcr, -900)
    }
    static MCursor(w, l, m, h) {
        if (!this.Mia(h) || (l & 0xFFFF) != 1)
            return
        DllCall("SetCursor", "ptr", DllCall("LoadCursor", "ptr", 0, "ptr", this.cursorI ? 32513 : 32512, "ptr"))
        return 1
    }
    static Busca(x, y) {
        i := this.hits.Length
        while i > 0 {
            q := this.hits[i--]
            if (x >= q.x && x < q.x + q.w && y >= q.y && y < q.y + q.h)
                return q
        }
        return 0
    }
    static sueltos := 0
    static MMueve(w, l, m, h) {
        if !this.Mia(h)
            return
        Critical
        p := this.XY(l), this.mx := p[1], this.my := p[2]
        ; se soltó el botón y el aviso no llegó: lo corta, pero solo si dos movimientos seguidos lo ven suelto
        ; (justo al apretar, Windows a veces todavía no lo cuenta como apretado)
        this.sueltos := this.arrastre && !Gfx.BotonAbajo() ? this.sueltos + 1 : 0
        if (this.sueltos >= 2) {
            this.arrastre := 0, this.presion := "", this.sueltos := 0, DllCall("ReleaseCapture"), this.Refresca()
            return 0
        }
        if this.sueltos                                     ; la primera vez solo espera: no mueve nada
            return 0
        if this.arrastre {
            this.arrastre.Call(p[1], p[2])
            if (this.presion = "graf")
                this.RefrescaIds("graf")
            else if !(this.presion = "barra.ajus" && Rueda.Muestra("ajus"))
                this.Refresca()
            return 0
        }
        t := Buffer(24, 0), NumPut("uint", 24, "uint", 2, "ptr", h, t), DllCall("TrackMouseEvent", "ptr", t)
        this.PonSobre(this.Busca(p[1], p[2]))
        return 0
    }
    static mx := 0, my := 0
    static animV := true, escala := 100, dpi := 96, abrir := "basica", autoCopia := false, atajo := false, inicioW := false
    static PonSobre(q) {
        id := q ? q.id : "", this.cursorI := q && q.texto
        if (id = "graf")
            this.gMouse := 1, this.RefrescaLectura()
        else if this.gMouse
            this.gMouse := 0, this.RefrescaIds("graf")
        if (id != this.sobre)
            ant := this.sobre, this.sobre := id, this.RefrescaIds(ant, id)
    }
    static MSale(w, l, m, h) {
        if !this.Mia(h)
            return
        if !this.arrastre
            this.PonSobre(0)
        if (m = 0x2A2)                                      ; al salir del botón, Windows repintaba el marco clásico
            return 0
    }
    ; Con la barra de título siempre puesta, cambiar el título o el ícono hace que Windows
    ; repinte su marco clásico encima de la ventana. Se hace con la ventana "oculta" para él.
    static MSinRepinte(w, l, m, h) {
        if (!this.Mia(h) || !DllCall("IsWindowVisible", "ptr", h))
            return
        e := DllCall("GetWindowLongPtrW", "ptr", h, "int", -16, "ptr")
        DllCall("SetWindowLongPtrW", "ptr", h, "int", -16, "ptr", e & ~0x10000000)
        r := DllCall("DefWindowProcW", "ptr", h, "uint", m, "ptr", w, "ptr", l, "ptr")
        DllCall("SetWindowLongPtrW", "ptr", h, "int", -16, "ptr", e)
        return r
    }
    static MBaja(w, l, m, h) {
        if !this.Mia(h)
            return
        Critical
        p := this.XY(l), q := this.Busca(p[1], p[2])
        DllCall("SetCapture", "ptr", h)
        this.presion := q ? q.id : ""
        f := this.Firma()
        if (q && q.baja)
            q.baja.Call(p[1], p[2], m = 0x203), this.Termina(f, q.id)
        else if q
            this.RefrescaIds(q.id)
        return 0
    }
    static MSube(w, l, m, h) {
        if !this.Mia(h)
            return
        Critical
        p := this.XY(l), q := this.Busca(p[1], p[2]), id := this.presion
        this.presion := "", this.arrastre := 0
        DllCall("ReleaseCapture")
        f := this.Firma()
        if (q && q.id = id && q.fn)
            q.fn.Call(), this.Termina(f, id)
        else
            this.RefrescaIds(id)
        return 0
    }
    static MSuelta(w, l, m, h) {
        if this.Mia(h)
            this.arrastre := 0, this.presion := ""
    }
    static MDer(w, l, m, h) {
        if !this.Mia(h)
            return
        p := this.XY(l), q := this.Busca(p[1], p[2])
        if (q && q.der)
            q.der.Call()
        return 0
    }
    static MRueda(w, l, m, h) {
        if !this.Mia(h)
            return
        Critical
        d := (w << 32 >> 48) / 120, p := this.XYp(l), q := this.Busca(p[1], p[2])
        if (q && q.id = "graf") {
            this.Zoom(0.85 ** d, p[1], p[2]), this.RefrescaIds("graf")
            return 0
        } else {
            k := ""
            for id, r in this.lim
                if (r.max > 0 && p[1] >= r.x && p[1] < r.x + r.w && p[2] >= r.y && p[2] < r.y + r.h && (!this.pop || id = "pop"))
                    k := id
            if (k != "")
                Rueda.Gira(k, -d * 90)
        }
        return 0
    }
    ; botón maximizar: Windows lo trata como parte del marco para mostrar los diseños de acople
    static MNcMueve(w, l, m, h) {
        if !this.Mia(h)
            return
        t := Buffer(24, 0), NumPut("uint", 24, "uint", 0x12, "ptr", h, t), DllCall("TrackMouseEvent", "ptr", t)
        n := w = 9 ? "w.max" : ""
        if (n != this.sobre)
            ant := this.sobre, this.sobre := n, this.gMouse := 0, this.RefrescaIds(ant, n)
        if (w = 9)                                          ; si Windows lo procesa, dibuja el botón clásico encima
            return 0
    }
    static MNcBaja(w, l, m, h) {
        if !this.Mia(h)
            return
        this.pop := 0
        if (w = 9) {
            this.presion := "w.max", this.Refresca()
            return 0
        }
    }
    static MNcSube(w, l, m, h) {
        if (this.Mia(h) && w = 9) {
            this.presion := "", this.Maximiza()
            return 0
        }
    }
    static Maximiza() => this.Estado(DllCall("IsZoomed", "ptr", this.hwnd) ? 9 : 3)
    ; Conservar WS_CAPTION permite pedir las animaciones de Windows. El marco
    ; queda a cargo de MCalcula y MZona durante toda la vida de la ventana.
    static abriendo := false, minimizada := false, copiaCompleta := false, fDesvela := ""
    static Vela() {                                         ; fondo liso hasta que el acrílico de Windows esté listo
        if (!Tema.entera || Tema.velo)
            return false
        Tema.velo := true, Tema.opaco := true, Tema.Margen(this.hwnd), this.sucio := "todo"
        return true
    }
    static Desvela(*) {
        if (!Tema.velo || this.minimizada || DllCall("IsIconic", "ptr", this.hwnd))
            return
        Tema.velo := false, Tema.opaco := Tema.opacoBase, Tema.Margen(this.hwnd), this.Refresca()
    }
    static DesvelaLuego() {
        if !this.fDesvela
            this.fDesvela := ObjBindMethod(this, "Desvela")
        SetTimer(this.fDesvela, -350)
    }
    static AlternaAnim() {
        this.animV := !this.animV
        Tema.Dwm(this.hwnd, 3, !this.animV)
    }
    ; Al volver de minimizada, Windows a veces muestra la ventana un instante antes de tener su
    ; imagen, y se ve toda blanca. Se la tapa desde que empieza a volver hasta que ya está dibujada.
    static tapaVuelta := false, fDestapa := "", fTermina := "", tVuelta := 0, planB := true
    static TaparVuelta() {
        this.tapaVuelta := true, this.Cubre(true), this.tVuelta := A_TickCount
        this.Registro("vuelve de minimizada: tapada")
        if !this.fDestapa
            this.fDestapa := ObjBindMethod(this, "Destapa", "seguridad")
        SetTimer(this.fDestapa, -700)
    }
    ; Plan A: solo se destapa cuando la copia cubrió todo el cliente en una sola región
    static TerminaVuelta(*) {
        if !this.tapaVuelta
            return
        if !this.fTermina
            this.fTermina := ObjBindMethod(this, "TerminaVuelta")
        h := this.hwnd
        if (this.pintando || DllCall("IsIconic", "ptr", h)) {
            SetTimer(this.fTermina, -15)
            return
        }
        if Tema.falso {                                     ; vidrio propio: su pintado ya es completo
            this.PresentaYa(), this.Espera("vidrio propio")
            return
        }
        this.PresentaYa()                                   ; dibuja lo que falte, sin borrar
        for c in WinGetControlsHwnd(h)                      ; el texto (RichEdit) se pinta solo: que lo haga ya
            if DllCall("IsWindowVisible", "ptr", c)
                DllCall("RedrawWindow", "ptr", c, "ptr", 0, "ptr", 0, "uint", 0x185)
        this.copiaCompleta := false
        ok := this.CopiaPrevia(h)
        falta := this.FaltaVer(h, &tipo)
        this.Medida(&pw, &ph)
        this.Registro("copia ok=" ok " region=" tipo " sin cubrir=" falta " cliente=" pw "x" ph " buffer=" Gfx.w "x" Gfx.h)
        if (ok && falta = 0)
            this.Espera("copia completa")
        else if (A_TickCount - this.tVuelta < 600)
            SetTimer(this.fTermina, -15)
        else
            this.Destapa("sin copia completa")
    }
    ; Cuántos píxeles del cliente (sin contar los controles hijos) quedan fuera de lo que se puede pintar
    static FaltaVer(h, &tipo) {
        tipo := 0, dc := DllCall("GetDC", "ptr", h, "ptr")
        if !dc
            return -1
        sis := DllCall("CreateRectRgn", "int", 0, "int", 0, "int", 0, "int", 0, "ptr")
        r := Buffer(16, 0), DllCall("GetClientRect", "ptr", h, "ptr", r), DllCall("MapWindowPoints", "ptr", h, "ptr", 0, "ptr", r, "uint", 2)
        todo := DllCall("CreateRectRgnIndirect", "ptr", r, "ptr")
        for c in WinGetControlsHwnd(h)
            if DllCall("IsWindowVisible", "ptr", c) {
                q := Buffer(16, 0), DllCall("GetWindowRect", "ptr", c, "ptr", q)
                hr := DllCall("CreateRectRgnIndirect", "ptr", q, "ptr"), DllCall("CombineRgn", "ptr", todo, "ptr", todo, "ptr", hr, "int", 4), DllCall("DeleteObject", "ptr", hr)
            }
        falta := -1
        if (DllCall("GetRandomRgn", "ptr", dc, "ptr", sis, "int", 4) = 1) {
            dif := DllCall("CreateRectRgn", "int", 0, "int", 0, "int", 0, "int", 0, "ptr")
            tipo := DllCall("CombineRgn", "ptr", dif, "ptr", todo, "ptr", sis, "int", 4)
            b := Buffer(16, 0), DllCall("GetRgnBox", "ptr", dif, "ptr", b)
            falta := tipo = 1 ? 0 : (NumGet(b, 8, "int") - NumGet(b, 0, "int")) * (NumGet(b, 12, "int") - NumGet(b, 4, "int"))
            DllCall("DeleteObject", "ptr", dif)
        }
        DllCall("DeleteObject", "ptr", sis), DllCall("DeleteObject", "ptr", todo), DllCall("ReleaseDC", "ptr", h, "ptr", dc)
        return falta
    }
    static Espera(motivo) {                                 ; dos cuadros de DWM antes de mostrarla
        DllCall("GdiFlush")
        try DllCall("dwmapi\DwmFlush")
        try DllCall("dwmapi\DwmFlush")
        this.Destapa(motivo)
    }
    static Destapa(motivo := "", *) {
        if !this.tapaVuelta
            return
        this.tapaVuelta := false, this.Cubre(false)
        SetTimer(this.fDestapa, 0)
        if this.fTermina
            SetTimer(this.fTermina, 0)
        this.Registro("destapada (" motivo ") a los " (A_TickCount - this.tVuelta) " ms")
    }
    static Registro(t) {                                    ; para diagnóstico; sin uso normal
    }
    ; Plan B: el fondo de la clase de la ventana con el color del tema, en vez del blanco
    static pincel := 0
    static PonPincel() {
        if (!this.planB || !this.hwnd)
            return
        c := Tema.P.fondo & 0xFFFFFF, cr := (c & 0xFF) << 16 | c & 0xFF00 | c >> 16
        nuevo := DllCall("gdi32\CreateSolidBrush", "uint", cr, "ptr")
        DllCall("SetClassLongPtrW", "ptr", this.hwnd, "int", -10, "ptr", nuevo, "ptr")
        for c in WinGetControlsHwnd(this.hwnd)              ; el RichEdit borra con el blanco de su clase antes de pintarse oscuro
            DllCall("SetClassLongPtrW", "ptr", c, "int", -10, "ptr", nuevo, "ptr")
        if this.pincel
            DllCall("gdi32\DeleteObject", "ptr", this.pincel)
        this.pincel := nuevo
        this.Registro("pincel de fondo " Format("{:06X}", c))
    }
    static Presenta(maximizada := false) {
        h := this.hwnd, antes := A_IsCritical
        Critical
        this.abriendo := true, this.copiaCompleta := false
        try {
            Tema.Dwm(h, 3, 1), this.Cubre(true), this.Vela()
            this.Medida(&pw, &ph)
            if (!maximizada && pw > 0 && ph > 0 && !this.pintando) {
                this.pintando := true, this.sucio := "todo"
                try
                    this.Renderiza(pw, ph)
                finally
                    this.pintando := false
            }
            if maximizada {
                ; Conservar el rectángulo normal para restaurar. Dibujar ya al
                ; tamaño final del área de trabajo mientras sigue cubierta.
                DllCall("ShowWindow", "ptr", h, "int", 3)
                if (!DllCall("IsZoomed", "ptr", h) && !DllCall("IsIconic", "ptr", h))
                    DllCall("ShowWindow", "ptr", h, "int", 3)
            } else {
                ; SWP_SHOWWINDOW | NOZORDER | NOMOVE | NOSIZE: se activa todavía tapada,
                ; así Windows no recalcula el marco (borde blanco) después de destaparla.
                ; El primer cuadro se copia antes de entregar el foco.
                if !DllCall("SetWindowPos", "ptr", h, "ptr", 0, "int", 0, "int", 0, "int", 0, "int", 0, "uint", 0x47)
                    DllCall("ShowWindow", "ptr", h, "int", 5)
            }
            this.PresentaYa()
            try DllCall("dwmapi\DwmFlush")
        } finally {
            this.abriendo := false
            this.Cubre(false), Tema.Dwm(h, 3, !this.animV)
            if Tema.velo
                this.DesvelaLuego()
            Critical(antes)
        }
    }
    static PresentaYa() {
        ; RDW_INVALIDATE | RDW_NOERASE | RDW_UPDATENOW | RDW_ALLCHILDREN
        DllCall("RedrawWindow", "ptr", this.hwnd, "ptr", 0, "ptr", 0, "uint", 0x1A1)
        DllCall("GdiFlush")
    }
    static MBorra(w, l, m, h) {
        if !this.Mia(h)
            return
        ; A veces WM_ERASEBKGND se adelanta a WM_WINDOWPOSCHANGED. El DC
        ; pertenece a Windows y puede cubrir solo una parte del cliente.
        if (w && (this.abriendo || this.minimizada))
            this.CopiaPrevia(h, w)
        return 1
    }
    static MPosCambiada(w, l, m, h) {
        if !this.Mia(h)
            return
        if DllCall("IsIconic", "ptr", h)
            this.minimizada := true, this.copiaCompleta := false
        else if (this.minimizada || this.abriendo)
            this.CopiaPrevia(h)
        ; Sin valor entero para que DefWindowProc envíe WM_SIZE y WM_MOVE.
    }
    static CopiaPrevia(h, prestado := 0) {
        if (this.copiaCompleta || this.pintando || !Gfx.g || Tema.falso || this.escUsada != Gfx.esc)
            return false
        if (DllCall("IsIconic", "ptr", h) || !DllCall("IsWindowVisible", "ptr", h))
            return false
        this.Medida(&pw, &ph)
        if (Gfx.w != pw || Gfx.h != ph)
            return false
        dc := prestado ? prestado : DllCall("GetDC", "ptr", h, "ptr")
        if !dc
            return false
        try {
            r := Buffer(16, 0)
            tipo := DllCall("GetClipBox", "ptr", dc, "ptr", r)
            if (tipo < 2)
                return false
            if !DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", pw, "int", ph, "ptr", Gfx.hdc, "int", 0, "int", 0, "uint", 0xCC0020)
                return false
            DllCall("GdiFlush")
            this.copiaCompleta := tipo = 2 && !NumGet(r, 0, "int64") && NumGet(r, 8, "int") = pw && NumGet(r, 12, "int") = ph
            return true
        } finally {
            if !prestado
                DllCall("ReleaseDC", "ptr", h, "ptr", dc)
        }
    }
    static Estado(n) {                                      ; 6 minimizar · 3 maximizar · 9 restaurar
        this.pop := 0
        DllCall("ShowWindow", "ptr", this.hwnd, "int", n)
        if (n != 6)
            this.Refresca()
    }
    static MSistema(w, l, m, h) {
        if !this.Mia(h)
            return
        k := w & 0xFFF0, n := k = 0xF020 ? 6 : k = 0xF030 ? 3 : k = 0xF120 ? 9 : 0
        if n {
            this.Estado(n)
            return 0
        }
    }
    ; Vidrio propio: si el fondo se arma después de mover la ventana, por un instante viaja pegado a ella.
    ; Por eso se arma antes, para el lugar al que va, y al llegar solo hay que mostrarlo.
    static previo := ""
    static Adelanta(x, y) {
        this.previo := "", this.Medida(&pw, &ph)
        WinGetPos(&vx, &vy, , , this.hwnd)
        if (vx = x && vy = y || !Gfx.g || Gfx.w != pw || Gfx.h != ph || this.sucio = "todo" || DllCall("IsIconic", "ptr", this.hwnd))
            return
        Papel.Junta(0, 0, pw, ph, x, y), this.previo := x "|" y
        if GetKeyState("LButton", "P")                      ; arrastrando: espera al comienzo de un cuadro, así el movimiento y el fondo salen juntos
            try DllCall("dwmapi\DwmFlush")
    }
    static MMovida(w, l, m, h) {
        if (!this.Mia(h) || !Tema.falso)
            return
        b := Buffer(8, 0), DllCall("ClientToScreen", "ptr", h, "ptr", b), k := this.previo, this.previo := ""
        if (k == NumGet(b, 0, "int") "|" NumGet(b, 4, "int") && Papel.lista == Papel.Llave(h)) {      ; ya lo armó Adelanta antes de moverse
            dc := DllCall("GetDCEx", "ptr", h, "ptr", 0, "uint", 0xA, "ptr")
            DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Gfx.w, "int", Gfx.h, "ptr", Papel.jdc, "int", 0, "int", 0, "uint", 0xCC0020)
            DllCall("ReleaseDC", "ptr", h, "ptr", dc), DllCall("GdiFlush")
            return
        }
        if (Papel.Vivo() && Gfx.g && !this.pintando && this.sucio = "" && Papel.lista == Papel.Llave(h)) {
            ; vidrio en vivo: mientras se arrastra, Windows no deja correr los temporizadores ni siempre redibuja,
            ; así que en cada movimiento se copia lo de atrás y se dibuja acá mismo
            Critical
            Papel.Junta(0, 0, Gfx.w, Gfx.h, NumGet(b, 0, "int"), NumGet(b, 4, "int"))
            dc := DllCall("GetDCEx", "ptr", h, "ptr", 0, "uint", 0xA, "ptr")
            DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Gfx.w, "int", Gfx.h, "ptr", Papel.jdc, "int", 0, "int", 0, "uint", 0xCC0020)
            DllCall("ReleaseDC", "ptr", h, "ptr", dc), DllCall("GdiFlush")
            return
        }
        if (k == NumGet(b, 0, "int") "|" NumGet(b, 4, "int") && Papel.lista == Papel.Llave(h)) {
            dc := DllCall("GetDCEx", "ptr", h, "ptr", 0, "uint", 0xA, "ptr")
            DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Gfx.w, "int", Gfx.h, "ptr", Papel.jdc, "int", 0, "int", 0, "uint", 0xCC0020)
            DllCall("ReleaseDC", "ptr", h, "ptr", dc), DllCall("GdiFlush")
            return
        }
        DllCall("InvalidateRect", "ptr", h, "ptr", 0, "int", 0), DllCall("UpdateWindow", "ptr", h)
    }
    static Late() {
        if (!this.activa || DllCall("IsIconic", "ptr", this.hwnd))
            return
        this.parpadeo := !this.parpadeo
        if !(this.EsCalc && this.justo)
            this.RefrescaIds(this.EsCalc || this.vista = "prog" ? "pant" : this.foco)
    }

    ; ── Teclado ────────────────────────────────────────────────────────
    static EsCalc => this.vista = "basica" || this.vista = "cient"
    static EdAct() {
        if this.EsCalc
            return this.ed
        if (this.vista = "prog")
            return this.pe
        return this.eds.Get(this.foco, 0)
    }
    static Suelta() {                                       ; pasa del resultado grande al modo edición
        this.justo := false, this.progJusto := false
    }
    static MTecla(vk, l, m, h) {
        if !this.Mia(h)
            return
        Critical
        ctrl := GetKeyState("Ctrl") && !GetKeyState("RAlt"), may := GetKeyState("Shift"), e := this.EdAct(), f := this.Firma()
        this.parpadeo := true
        if (m = 0x104) {
            if (vk = 0x73)
                SetTimer((*) => ExitApp(), -1)
            else
                return
            return 0
        }
        if (vk = 0x1B) {
            if this.pop
                this.pop := 0
            else if this.EsCalc
                this.Cmd("C")
            else if (this.vista = "prog")
                this.PCmd("AC")
            this.Termina(f)
            return 0
        }
        if this.pop {
            n := this.pop.items.Length
            if (vk = 0x26 || vk = 0x28)
                this.pop.cur := Mod(Max(this.pop.cur, 0) + (vk = 0x28 ? 0 : n - 2) + (this.pop.cur ? 0 : vk = 0x28 ? 0 : 1), n) + 1, this.PopVe()
            else if (vk = 0x0D && this.pop.cur)
                this.PopElige(this.pop.cur)
            this.Termina(f)
            return 0
        }
        if ctrl {
            switch vk {
                case 0x43: this.Copia()
                case 0x58:
                    if (e && e.Sel != "")
                        A_Clipboard := e.Sel, this.Suelta(), e.Guarda(), e.Quita(), this.Aviso("Cortado")
                case 0x56: this.Pega()
                case 0x41:
                    if e
                        this.Suelta(), e.a := 0, e.c := StrLen(e.t)
                case 0x5A:
                    if e
                        this.Suelta(), e.Deshace()
                case 0x48: this.histOn := !this.histOn
                case 0x54: this.Siempre()
                case 0x08:
                    if e
                        this.Suelta(), e.Pon("")
                case 0x25, 0x27:
                    if e
                        this.Suelta(), e.Mueve(vk = 0x25 ? 0 : 9999, may)
                default:
                    if (vk >= 0x31 && vk <= 0x39)
                        this.Ir(this.vistas[vk - 0x30][1])
                    else
                        return
            }
            this.Termina(f)
            return 0
        }
        if (vk = 0x0D) {
            if this.EsCalc
                this.Igual()
            else if (this.vista = "prog")
                this.PIgual()
            this.Termina(f)
            return 0
        }
        if (vk = 0x09) {
            this.SigFoco(may ? -1 : 1), this.Termina(f)
            return 0
        }
        if (vk = 0x78 && this.EsCalc) {
            this.Cmd("±"), this.Termina(f)
            return 0
        }
        if (vk = 0x21 || vk = 0x22) {
            for id, r in this.lim
                if (r.max > 0 && id != "hist")
                    this.scr[id] := Max(0, Min(r.max, this.scr.Get(id, 0) + (vk = 0x22 ? 1 : -1) * r.h * 0.8))
            this.Termina(f)
            return 0
        }
        if ((vk = 0x26 || vk = 0x28) && !this.EsCalc) {     ; flechas: suben y bajan la página
            for id, r in this.lim
                if (r.max > 0)
                    this.scr[id] := Max(0, Min(r.max, this.scr.Get(id, 0) + (vk = 0x28 ? 56 : -56)))
            this.Refresca()
            return 0
        }
        if !e
            return
        switch vk {
            case 0x08:
                if (this.justo || this.progJusto) && e.a = e.c
                    this.Suelta(), e.Pon("")
                else
                    e.Atras()
            case 0x2E: this.Suelta(), e.Supr()
            case 0x25:
                p := !may && e.a != e.c ? Min(e.a, e.c) : e.c - (e.calc && !may ? Max(1, e.Pieza()) : 1)
                this.Suelta(), e.Mueve(p, may)
            case 0x27: this.Suelta(), e.Mueve(!may && e.a != e.c ? Max(e.a, e.c) : e.c + 1, may)
            case 0x24: this.Suelta(), e.Mueve(0, may)
            case 0x23: this.Suelta(), e.Mueve(9999, may)
            case 0x6E:                                      ; coma o punto del teclado numérico
                this.saltaLetra := A_TickCount
                if this.EsCalc
                    this.Mete(Motor.coma ? "," : ".", "n")
                else if (this.vista != "prog")
                    e.Mete(Motor.coma ? "," : ".")
            default: return
        }
        this.error := "", this.Termina(f)
        return vk = 0x6E ? "" : 0
    }
    static saltaLetra := 0
    static MLetra(w, l, m, h) {
        if !this.Mia(h)
            return
        Critical
        if (w < 32 || w = 127 || GetKeyState("Ctrl") && !GetKeyState("RAlt") || this.pop)
            return 0
        c := Chr(w), e := this.EdAct(), f := this.Firma()
        if (c = "." || c = ",") && A_TickCount - this.saltaLetra < 60 {
            this.saltaLetra := 0
            return 0
        }
        if this.EsCalc
            switch c {
                case "=": this.Igual()
                case "*": this.Mete("×", "o")
                case "/": this.Mete("÷", "o")
                case "+", "-", "^": this.Mete(c, "o")
                case "!", "%", "²", "³": this.Mete(c, "p")
                case ".", ",": this.Mete(Motor.coma ? "," : ".", "n")
                case " ": this.Suelta(), this.ed.Mete(" ")
                default:
                    if RegExMatch(c, "[0-9A-Za-z();πñáéíóúÁÉÍÓÚ√∛]")
                        this.Mete(c, "n")
            }
        else if (this.vista = "prog") {
            c := StrUpper(c)
            switch c {
                case "=": this.PIgual()
                case "&": this.PMete(" AND ", 1)
                case "|": this.PMete(" OR ", 1)
                case "^": this.PMete(" XOR ", 1)
                case "~": this.PMete("NOT ")
                case "<": this.PMete(" << ", 1)
                case ">": this.PMete(" >> ", 1)
                case "%": this.PMete(" mod ", 1)
                case "*": this.PMete("×", 1)
                case "/": this.PMete("÷", 1)
                case "+", "-": this.PMete(c, 1)
                case "(", ")": this.PMete(c)
                default:
                    d := InStr("0123456789ABCDEF", c)
                    if (d && d <= Prog.sis)
                        this.PMete(c)
            }
        } else if e
            e.Mete(c)
        this.Termina(f)
        return 0
    }
    static SigFoco(d) {
        L := this.Campos()
        if !L.Length
            return
        i := 1
        for id in L
            if (id = this.foco)
                i := Mod(A_Index - 1 + d + L.Length, L.Length) + 1
        this.PonFoco(L[i])
    }
    static PonFoco(id) {
        this.foco := id, e := this.eds.Get(id, 0)
        if e
            e.a := 0, e.c := StrLen(e.t)
    }
    static Campos() {
        r := []
        if (this.vista = "graf")
            return ["g1", "g2", "g3", "g4"]
        if (this.vista = "conv")
            return ["cv"]
        if (this.vista = "mon")
            return ["mv"]
        if Calculos.def.Has(this.vista)
            for c in this.Pesta().c
                if (c.Length < 4)
                    r.Push(this.Clave(c[1]))
        return r
    }
    static FocoInicial() {
        this.PreparaEds(), L := this.Campos()
        this.foco := ""
        if L.Length
            this.PonFoco(L[1])
    }
    static PreparaEds() {
        for k, v in Map("g1", "sen(x)", "g2", "x^2 / 4 - 2", "g3", "", "g4", "", "cv", "1", "mv", "1")
            if !this.eds.Has(k)
                this.eds[k] := Ed(v)
        if Calculos.def.Has(this.vista)
            for c in this.Pesta().c {
                id := this.Clave(c[1])
                if (c.Length < 4 && !this.eds.Has(id))
                    this.eds[id] := Ed(c[3] = "@hoy" ? Calculos.hoy : Motor.coma ? c[3] : StrReplace(c[3], ",", "."))
                else if (c.Length >= 4 && !this.sel.Has(id))
                    this.sel[id] := c[3]
            }
    }
    static Pesta() => Calculos.def[this.vista][this.tab.Get(this.vista, 1)]
    static Clave(k) => this.vista "." this.tab.Get(this.vista, 1) "." k
    static Ir(v) {
        this.vista := v, this.pop := 0, this.FocoInicial(), this.Refresca()
        if (v = "mon")
            Moneda.Entra()
    }
    static IrTab(i) {
        this.tab[this.vista] := i, this.scr[this.vista] := 0, this.FocoInicial()
    }

    ; ── Calculadora ────────────────────────────────────────────────────
    ; tipo: n número/constante · o operador · p posfijo · f función que abre paréntesis
    static Mete(s, tipo := "n") {
        e := this.ed, this.error := "", this.parpadeo := true
        if this.justo {
            this.justo := false, neg := SubStr(e.t, 1, 1) = "-"
            if (tipo = "f") {
                t := e.t
                e.Pon(InStr(s, "`;") ? s : s t ")")
                return
            }
            if (tipo = "n" && s != ")")
                e.Pon("")
            else if (neg && (tipo = "p" || s = "^"))
                e.Pon("(" e.t ")")
        }
        iz := RTrim(e.Izq)
        if (tipo = "o" && e.a = e.c) {
            if (iz = "" && s != "-")
                e.Mete("0")
            else if RegExMatch(iz, "( mod| nCr| nPr|[+\-×÷^])$", &m) && !(s = "-" && InStr("×÷^", m[1])) {
                n := StrLen(e.Izq) - StrLen(iz) + m.Len     ; cambia el operador en lugar de repetirlo
                e.Guarda(), e.t := SubStr(e.t, 1, e.c - n) SubStr(e.t, e.c + 1), e.c -= n, e.a := e.c
                if (e.c = 0 && s != "-")
                    e.Mete("0")
            }
            else if (RegExMatch(iz, "[(;]$") && s != "-")
                return
        } else if (tipo = "p" && (iz = "" || RegExMatch(iz, "[(;]$")))
            return
        e.Mete(s)
    }
    static Vivo() {                                         ; resultado mientras se escribe
        k := this.ed.t "|" Motor.ang "|" this.ver "|" Motor.ans
        if (k == this.vivoK)
            return this.vivoV
        this.vivoK := k, this.vivoV := ""
        if (this.ed.t != "" && !InStr(this.ed.t, "azar") && !InStr(this.ed.t, "rand"))
            try this.vivoV := Motor.Calc(this.ed.t)
        return this.vivoV
    }
    static Igual() {
        e := this.ed, t := Trim(e.t)
        if (t = "")
            return
        if this.justo {
            if (this.repite = "")
                return
            t .= this.repite                                ; repetir = repite la última operación
        }
        try v := Motor.Calc(t)
        catch Error as er {
            this.error := er.Extra = "calc" ? er.Message : "No se puede calcular"
            return
        }
        StrReplace(t, "(", "(", , &na), StrReplace(t, ")", ")", , &nc)
        loop na - nc
            t .= ")"
        this.repite := RegExMatch(t, "([+\-×÷^][\d.,]+)$", &m) && m.Pos > 1 ? m[1] : ""
        this.previa := t, this.error := ""
        this.hist.Push({e: t, v: v}), this.nCuentas++
        if (this.hist.Length > 300)
            this.hist.RemoveAt(1)
        this.scr["hist"] := 0
        this.PonRes(v)
        if this.autoCopia
            this.CopiaT(Motor.Fmt(v, false))
    }
    static PonRes(v) {
        s := Motor.Fmt(v, false, "Auto"), this.ed.Pon(s)
        Motor.ans := v, Motor.ansAbs := Abs(v), Motor.ansTxt := LTrim(s, "-"), this.justo := true, this.justoV := v
    }
    static Valor() {
        if this.justo
            return this.justoV
        v := this.Vivo()
        return v = "" ? 0 : v
    }
    static Cmd(k) {
        e := this.ed, this.parpadeo := true
        if (k != "=")
            this.error := ""
        switch k {
            case "=": this.Igual()
            case "C": e.Pon(""), this.previa := "", this.justo := false
            case "CE":
                if this.justo
                    e.Pon(""), this.justo := false
                else
                    e.Guarda(), e.c := e.a := StrLen(e.t), e.t := RegExReplace(e.t, "(?:[\d.,]+(?:E-?\d+)?|.)$"), e.c := e.a := StrLen(e.t)
            case "⌫":
                if this.justo
                    e.Pon(""), this.justo := false
                else
                    e.Atras()
            case "±":
                this.justo := false, iz := e.Izq, dr := SubStr(e.t, e.c + 1)
                if RegExMatch(iz, "\(-([\d.,]+(?:E-?\d+)?)\)?$", &m)
                    n := SubStr(iz, 1, m.Pos - 1) m[1]
                else if RegExMatch(iz, "^-([\d.,]+(?:E-?\d+)?)$", &m)
                    n := m[1]
                else if RegExMatch(iz, "([\d.,]+(?:E-?\d+)?)$", &m)
                    n := m.Pos = 1 ? "-" m[1] : SubStr(iz, 1, m.Pos - 1) "(-" m[1] ")"
                else
                    n := iz "-"
                e.Pon(n dr), e.c := e.a := StrLen(n)
            case "2nd": this.segunda := !this.segunda
            case "hyp": this.hiper := !this.hiper
            case "ang": Motor.ang := Motor.ang = "DEG" ? "RAD" : Motor.ang = "RAD" ? "GRA" : "DEG"
            case "MC": this.mem := 0, this.hayMem := false
            case "MR":
                if this.hayMem
                    this.Mete((this.mem < 0 ? "(" : "") Motor.Fmt(this.mem, false, "Auto") (this.mem < 0 ? ")" : ""), "n")
            case "M+", "M-", "MS":
                v := this.Valor()
                this.mem := k = "MS" ? v : Motor.Sum(this.mem, k = "M+" ? v : -v), this.hayMem := true
                this.Aviso("Memoria: " Motor.Fmt(this.mem))
        }
    }
    static Fallo(e, modo) {                                 ; un error inesperado queda anotado, sin cartel
        try DirCreate(this.dir), FileAppend(A_Now "  " this.version "  " Type(e) ": " e.Message " | " e.Extra " | " e.What " L" e.Line "`n", this.dir "\errores.txt", "UTF-8")
        this.pintando := false, this.clips := []
        try SetTimer(() => this.Refresca(), -50)
        return 1
    }
    static Copia() {
        e := this.EdAct(), t := e ? e.Sel : ""
        if (t = "") {
            if this.EsCalc
                t := this.justo ? Motor.Fmt(this.justoV, false) : (v := this.Vivo()) != "" ? Motor.Fmt(v, false) : e.t
            else if (this.vista = "prog")
                t := Prog.Txt(this.progVal, Prog.sis)
            else if e
                t := e.t
        }
        this.CopiaT(t)
    }
    static CopiaT(t) {
        if (t = "")
            return
        A_Clipboard := t, this.Aviso("Copiado: " (StrLen(t) > 40 ? SubStr(t, 1, 40) "…" : t))
    }
    static Pega() {
        t := Trim(A_Clipboard, " `t`r`n"), e := this.EdAct()
        if (t = "" || !e || StrLen(t) > 20000)
            return
        mult := !this.EsCalc && this.vista != "prog"
        t := RegExReplace(t, "[\r\n]+", mult ? "`; " : " "), t := RegExReplace(t, "\t+", " ")
        if this.EsCalc {
            t := RegExReplace(StrReplace(StrReplace(StrReplace(t, "*", "×"), "/", "÷"), "−", "-"), "[$€=]")
            if (StrLen(t) > 500)
                return this.Aviso("El texto es demasiado largo")
            this.Mete(t, "n")
        } else if (this.vista = "prog")
            this.PMete(StrUpper(RegExReplace(t, "i)^0x|\s")))
        else
            e.Mete(t)
        this.error := ""
    }
    static Aviso(t) {
        this.avisoT := t, SetTimer(this.fAviso, StrLen(t) > 34 ? -4500 : -1600), this.Refresca()
    }
    static FinAviso() {
        this.avisoT := "", this.Refresca()
    }
    static Siempre() {
        this.fijada := !this.fijada, WinSetAlwaysOnTop(this.fijada, this.hwnd)
        this.Aviso(this.fijada ? "Siempre visible: activado" : "Siempre visible: desactivado")
    }

    ; ── Programador ────────────────────────────────────────────────────
    static PMete(s, op := false) {
        this.progErr := ""
        if (this.progJusto && !op)
            this.pe.Pon("")
        this.progJusto := false
        if (op && this.pe.t = "" && s != "-")
            this.pe.Mete("0")
        this.pe.Mete(s)
    }
    static PVivo() {
        k := this.pe.t "|" Prog.sis "|" Prog.bits
        if (k != this.progK) {
            this.progK := k
            if (this.pe.t = "")
                this.progVal := 0
            else
                try this.progVal := Prog.Calc(this.pe.t)
        }
        return this.progVal
    }
    static PIgual() {
        if (this.pe.t = "")
            return
        try v := Prog.Calc(this.pe.t)
        catch Error as er {
            this.progErr := er.Extra = "calc" ? er.Message : "No se puede calcular"
            return
        }
        this.progErr := "", this.PPon(v), this.progJusto := true
    }
    static PPon(v) {
        this.progVal := v, this.pe.Pon(Prog.Txt(v, Prog.sis)), this.progK := ""
    }
    static PCmd(k) {
        this.progErr := ""
        switch k {
            case "=": this.PIgual()
            case "AC": this.pe.Pon(""), this.progVal := 0, this.progJusto := false
            case "⌫":
                if this.progJusto
                    this.PCmd("AC")
                else
                    this.pe.Atras()
            case "±": this.PPon(Prog.Ajusta(-this.PVivo()))
        }
    }
    static PBase(b) {
        v := this.PVivo(), vac := this.pe.t = "", Prog.sis := b, this.progErr := ""
        if !vac
            this.PPon(v)
    }
    static PBits(n) {
        v := this.PVivo(), vac := this.pe.t = "", Prog.bits := n, this.progErr := ""
        if !vac
            this.PPon(Prog.Ajusta(v))
    }
    static PBit(i) {
        this.PPon(Prog.Ajusta(this.PVivo() ^ (1 << i))), this.progJusto := false, this.progErr := ""
    }

    ; ══ Pintado ════════════════════════════════════════════════════════
    static Hit(id, x, y, w, h, fn := 0, baja := 0, texto := false, der := 0) {
        if this.clips.Length {
            c := this.clips[-1], x2 := Min(x + w, c[1] + c[3]), y2 := Min(y + h, c[2] + c[4])
            x := Max(x, c[1]), y := Max(y, c[2]), w := x2 - x, h := y2 - y
            if (w <= 0 || h <= 0)
                return
        }
        this.hitsN.Push({id: id, x: x, y: y, w: w, h: h, fn: fn, baja: baja, texto: texto, der: der})
    }
    static Clip(x, y, w, h) {
        if this.clips.Length {
            c := this.clips[-1], x2 := Min(x + w, c[1] + c[3]), y2 := Min(y + h, c[2] + c[4])
            x := Max(x, c[1]), y := Max(y, c[2]), w := Max(0, x2 - x), h := Max(0, y2 - y)
        }
        this.clips.Push([x, y, w, h]), Gfx.Recorte(x, y, w, h)
    }
    static ClipFin() {
        if this.clips.Length
            this.clips.Pop()
        if this.clips.Length
            Gfx.Recorte(this.clips[-1]*)
        else
            Gfx.SinRecorte()
    }
    static Brillo(id) {                                     ; 0..1, transición suave al pasar el mouse
        obj := this.sobre == id, v := this.anim.Get(id, 0)
        if (obj && v < 1)
            v := Min(1, v + (this.animV ? this.dt / 90 : 1)), this.animando := true
        else if (!obj && v > 0)
            v := Max(0, v - (this.animV ? this.dt / 160 : 1)), this.animando := true
        if v
            this.anim[id] := v
        else if this.anim.Has(id)
            this.anim.Delete(id)
        return v
    }
    static Fondo(id, x, y, w, h, r, base := 0) {
        P := Tema.P
        if Gfx.Fuera(x, y, w, h)
            return
        if base
            Gfx.Caja(x, y, w, h, r, base)
        if (this.presion == id && this.sobre == id)
            Gfx.Caja(x, y, w, h, r, P.aprieta)
        else if (v := this.Brillo(id))
            Gfx.Caja(x, y, w, h, r, (Round((P.sobre >> 24) * v) << 24) | (P.sobre & 0xFFFFFF))
    }
    static BIcono(id, x, y, w, h, ic, fn, on := false, tam := 16, r := 6) {
        this.Fondo(id, x, y, w, h, r, on ? Tema.P.sel : 0)
        Gfx.Icono(ic, x + (w - tam) / 2, y + (h - tam) / 2, tam, on ? Tema.P.acento : Tema.P.texto2, 1.35)
        this.Hit(id, x, y, w, h, fn)
    }
    static Ficha(id, x, y, t, on, fn, h := 30) {            ; pestaña tipo píldora. Devuelve el ancho
        P := Tema.P, w := Gfx.Mide(t, 13) + 24
        this.Fondo(id, x, y, w, h, h / 2, on ? P.acento : P.num)
        if !on
            Gfx.Borde(x, y, w, h, h / 2, P.borde)
        Gfx.Texto(t, x, y - 1, w, h, 13, on ? P.enAcento : P.texto2, 1, on ? "s" : "n")
        this.Hit(id, x, y, w, h, fn)
        return w
    }
    static Fichas(pre, x, y, w, L, act, met) {              ; varias pestañas con salto de línea. Devuelve el y final
        x0 := x
        for t in L {
            an := Gfx.Mide(t, 13) + 24
            if (x > x0 && x + an > x0 + w)
                x := x0, y += 36
            x += this.Ficha(pre A_Index, x, y, t, A_Index = act, ObjBindMethod(this, met, A_Index)) + 6
        }
        return y + 30
    }
    static Campo(id, x, y, w, h, mono := false, mal := false) {
        P := Tema.P, e := this.eds[id], f := this.foco = id
        this.Fondo(id, x, y, w, h, 6, P.campo)
        Gfx.Borde(x, y, w, h, 6, mal ? P.peligro : f ? P.acento : P.borde, f || mal ? 1.4 : 1)
        this.Hit(id, x, y, w, h, 0, ObjBindMethod(this, "CampoBaja", id), true)
        e.Dibuja(x + 11, y, w - 22, h, 15, mono ? "m" : "n", P.texto, false, f)
    }
    static CampoBaja(id, x, y, doble) {
        e := this.eds[id], this.foco := id, this.parpadeo := true
        this.TomaTexto(e, x, doble)
    }
    static TomaTexto(e, x, doble) {
        if doble
            e.a := 0, e.c := StrLen(e.t)
        else
            e.c := e.a := e.PosDe(x), this.arrastre := (mx, my) => e.c := e.PosDe(mx)
    }
    static Combo(id, x, y, w, h, items, act, fn) {          ; lista desplegable
        P := Tema.P, ab := this.pop && this.pop.id = id
        this.Fondo(id, x, y, w, h, 6, P.num), Gfx.Borde(x, y, w, h, 6, ab ? P.texto3 : P.borde)
        Gfx.Texto(act ? items[act] : "", x + 11, y, w - 38, h, 14, P.texto, 0, "n", true)
        Gfx.Icono("combo", x + w - 27, y + (h - 15) / 2, 15, P.texto2, 1.3)
        this.Hit(id, x, y, w, h, 0, ObjBindMethod(this, "PopAbre", id, x, y, w, h, items, act, fn))
    }
    static PopAbre(id, x, y, w, h, items, act, fn, *) {
        this.Medida(&pw, &ph), H1 := ph / Gfx.esc, W1 := pw / Gfx.esc
        an := w
        for t in items
            an := Max(an, Gfx.Mide(t, 14) + 58)
        al := Min(items.Length * 34 + 8, H1 - 60)
        py := y + h + 4
        if (py + al > H1 - 8)
            py := y - al - 4 >= 44 ? y - al - 4 : Max(44, H1 - 8 - al)
        this.pop := {id: id, x: Min(x, W1 - an - 8), y: py, w: an, h: al, items: items, act: act, fn: fn, cur: act}
        this.scr["pop"] := 0, this.lim["pop"] := {x: 0, y: 0, w: 0, h: 0, max: Max(0, items.Length * 34 + 8 - al)}, this.PopVe()
    }
    static PopVe() {                                        ; mantiene visible la opción marcada
        q := this.pop
        if !q.cur
            return
        s := this.scr.Get("pop", 0), y := (q.cur - 1) * 34
        this.scr["pop"] := Max(0, Min(this.lim["pop"].max, y < s ? y : y + 42 > s + q.h ? y + 42 - q.h : s))
    }
    static PopElige(i) {
        f := this.pop.fn, this.pop := 0, f.Call(i)
    }
    static PintaPop(W, H) {
        P := Tema.P, q := this.pop
        this.Hit("pop.fondo", 0, 0, W, H, 0, (*) => this.pop := 0)
        loop 5
            Gfx.Caja(q.x - A_Index, q.y - A_Index + 3, q.w + A_Index * 2, q.h + A_Index * 2, 8 + A_Index, 0x0C000000)
        Gfx.Caja(q.x, q.y, q.w, q.h, 8, P.tarjeta), Gfx.Borde(q.x, q.y, q.w, q.h, 8, P.borde)
        this.Hit("pop.caja", q.x, q.y, q.w, q.h)
        s := this.scr.Get("pop", 0)
        this.lim["pop"] := {x: q.x, y: q.y, w: q.w, h: q.h, max: Max(0, q.items.Length * 34 + 8 - q.h)}
        this.Clip(q.x, q.y + 1, q.w, q.h - 2)
        for t in q.items {
            y := q.y + 4 + (A_Index - 1) * 34 - s
            if (y > q.y + q.h || y < q.y - 34)
                continue
            this.Fondo("pop." A_Index, q.x + 4, y, q.w - 8, 33, 5, A_Index = q.cur ? P.sel : 0)
            Gfx.Texto(t, q.x + 15, y, q.w - 50, 33, 14, P.texto)
            if (A_Index = q.act)
                Gfx.Icono("ok", q.x + q.w - 33, y + 8.5, 16, P.acento, 1.6)
            this.Hit("pop." A_Index, q.x + 4, y, q.w - 8, 33, ObjBindMethod(this, "PopElige", A_Index))
        }
        this.ClipFin(), this.Barra("pop")
    }
    static Barra(k) {                                       ; barra de desplazamiento fina
        r := this.lim[k]
        if (r.max <= 0)
            return
        al := Max(24, r.h * r.h / (r.h + r.max)), y := r.y + 3 + (r.h - 6 - al) * this.scr.Get(k, 0) / r.max
        id := "barra." k, an := this.presion = id || this.sobre = id ? 6 : 3
        Gfx.Caja(r.x + r.w - 4 - an, y, an, al, an / 2, Tema.P.texto3)
        this.Hit(id, r.x + r.w - 14, r.y, 14, r.h, 0, ObjBindMethod(this, "BarraBaja", k, al))
    }
    static BarraBaja(k, al, x, y, doble) {                  ; arrastrar la barra con el mouse
        r := this.lim[k], util := r.h - 6 - al, y0 := r.y + 3 + util * this.scr.Get(k, 0) / r.max
        d := y >= y0 && y <= y0 + al ? y - y0 : al / 2
        mv(mx, my) {
            this.scr[k] := Max(0, Min(r.max, (my - d - r.y - 3) / Max(1, util) * r.max))
        }
        mv(x, y), this.arrastre := mv
    }
    ; zona con desplazamiento: AbreZona(...) → dibujar desde el y devuelto → CierraZona(k, yFinal)
    static AbreZona(k, x, y, w, h) {
        this.zona := {x: x, y: y, w: w, h: h}, this.Clip(x, y, w, h)
        mx := this.limV.Has(k) ? this.limV[k].max : 0
        this.scr[k] := Max(0, Min(this.scr.Get(k, 0), mx))
        return y - this.scr[k] + 0.002                      ; así lo que cae justo entre dos píxeles redondea siempre para el mismo lado
    }
    static CierraZona(k, yFin) {
        z := this.zona, tot := Round(yFin - (z.y - this.scr[k]) - 0.002, 3)
        this.ClipFin()
        this.lim[k] := {x: z.x, y: z.y, w: z.w, h: z.h, max: Max(0, tot - z.h), s0: this.scr[k]}
        this.Barra(k)
        if (this.scr[k] > this.lim[k].max)
            this.sigue := true
    }

    static Pinta(W, H, zona := 0) {
        P := Tema.P, this.hitsN := [], this.clips := [], this.limV := this.lim
        if !zona
            this.lim := Map()
        Gfx.Zona(zona)
        if zona
            this.Clip(zona*)
        DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", Gfx.g, "int", Gfx.Suavizado())
        Gfx.Limpia(Tema.opaco ? (P.fondo | 0xFF000000) : P.fondo)
        vidrio := Tema.material = "HyperGlass" && !Tema.opaco
        if vidrio
            Gfx.Degrade(0, 0, W, 130, 0, P.oscuro ? 0x20FFFFFF : 0x50FFFFFF, 0x00FFFFFF)

        ; barra lateral
        ancha := this.lateral && W >= 820, lw := ancha ? 196 : 56
        this.BIcono("b.panel", 10, 6, 34, 30, "panel", () => this.lateral := !this.lateral)
        Gfx.Texto(this.nombre, 54, 0, 200, 41, 13, P.texto2)
        y := 48, paso := Min(38, (H - 90) / 16.4), yp := -1
        for q in this.vistas {
            if (A_Index = 5) {
                if ancha
                    Gfx.Texto("Herramientas", 20, y + 2, 150, 22, 12, P.texto3)
                else
                    Gfx.Linea(18, y + 13, 38, y + 13, P.divisor)
                y += 25
            }
            if (this.vista = q[1])
                yp := y
            y += paso
        }
        if (this.vista = "ajus")
            yp := H - paso - 8
        ; la selección se desliza hasta la opción elegida
        if (this.pildora < 0 || this.altoPrev != H)
            this.pildora := yp
        this.altoPrev := H, df := yp - this.pildora
        if zona                                             ; solo avanza cuando se redibuja la barra lateral completa
            this.sigue := this.sigue || Abs(df) > 0
        else if (Abs(df) > 0.6)
            this.pildora += df * (this.animV ? Min(1, this.dt / 45) : 1), this.sigue := true
        else
            this.pildora := yp
        Gfx.Caja(8, this.pildora, lw - 16, paso - 3, 6, P.sel)
        if vidrio
            Gfx.Borde(8, this.pildora, lw - 16, paso - 3, 6, 0x30FFFFFF)
        Gfx.Caja(8, this.pildora + paso / 2 - 9.5, 3, 16, 1.5, P.acento)
        y := 48
        if (!zona || zona[1] <= lw)
            for q in this.vistas {
                y += A_Index = 5 ? 25 : 0
                this.Nav(q, y, lw, paso, ancha), y += paso
            }
        this.Nav(["ajus", "Ajustes", "ajus"], H - paso - 8, lw, paso, ancha)

        ; panel de contenido
        Gfx.Caja(lw, 42, W + 20, H + 20, 9, P.panel), Gfx.Borde(lw, 42, W + 20, H + 20, 9, P.borde)
        x := lw, y := 43, an := W - lw, al := H - 43
        if (zona && (zona[1] + zona[3] < lw || zona[2] + zona[4] < 43)) {
            ; la zona a redibujar no toca el contenido
        } else if (this.EsCalc) {
            hw := this.histOn && an >= 600 ? Min(300, an * 0.32) : 0
            this.VCalc(x + 14, y, an - hw - 28, al - 14)
            if (hw && !(zona && Gfx.Fuera(x + an - hw, y, hw, al)))
                this.VHist(x + an - hw, y, hw, al)
        } else if (this.vista = "prog")
            this.VProg(x + 14, y, an - 28, al - 14)
        else if (this.vista = "graf")
            this.VGraf(x + 20, y, an - 40, al - 16)
        else if (this.vista = "conv")
            this.VConv(x, y, an, al)
        else if (this.vista = "mon")
            this.VMon(x, y, an, al)
        else if (this.vista = "ajus")
            this.VAjus(x, y, an, al)
        else
            this.VForm(x, y, an, al)

        ; botones de la ventana
        for q in [["w.cerrar", "cerrar", () => ExitApp()], ["w.max", DllCall("IsZoomed", "ptr", this.hwnd) ? "rest" : "maxi", 0], ["w.min", "min", () => this.Estado(6)]] {
            x := W - 44 * A_Index
            if (A_Index = 1) {
                if (v := this.Brillo(q[1]))
                    Gfx.Caja(x, 0, 60, 34, 0, (Round(v * 255) << 24) | 0xC42B1C)
                c := v > 0.5 ? 0xFFFFFFFF : P.texto
            } else
                this.Fondo(q[1], x, 0, 44, 34, 0), c := P.texto
            Gfx.Icono(q[2], x + 15, 10, 14, c, 1.1), this.Hit(q[1], x, 0, 44, 34, q[3])
        }
        x := W - 132 - 40
        this.BIcono("b.pin", x, 5, 32, 30, "pin", ObjBindMethod(this, "Siempre"), this.fijada)
        if this.EsCalc
            this.BIcono("b.hist", x - 36, 5, 32, 30, "hist", () => this.histOn := !this.histOn, this.histOn)
        Actualiza.Arriba(x - (this.EsCalc ? 46 : 10), 7)

        if this.maxi {
        } else if vidrio {                                  ; reflejo en el borde del vidrio
            Gfx.Borde(0, 0, W, H, 8, P.oscuro ? 0x38FFFFFF : 0x90FFFFFF, 1.2)
            Gfx.Linea(10, 1, W * 0.55, 1, 0x70FFFFFF, 1)
        } else if !Tema.opaco
            Gfx.Borde(0, 0, W, H, 8, P.borde)
        if this.pop
            this.PintaPop(W, H)
        if this.eligeV
            this.PintaIdioma(W, H)
        if (this.avisoT != "") {
            aw := Gfx.Mide(this.avisoT, 13) + 36, x := (W + lw - aw) / 2
            Gfx.Caja(x, H - 58, aw, 36, 18, P.tarjeta), Gfx.Borde(x, H - 58, aw, 36, 18, P.borde)
            Gfx.Texto(this.avisoT, x, H - 59, aw, 36, 13, P.texto, 1)
        }
        if zona
            this.ClipFin(), Gfx.Zona()
        else {
            this.hits := this.hitsN, this.rects := Map()
            for q in this.hits
                this.rects[q.id] := [q.x, q.y, q.w, q.h]
            viejos := []
            for id in this.anim
                if !this.rects.Has(id)
                    viejos.Push(id)
            for id in viejos
                this.anim.Delete(id)
        }
    }
    static altoPrev := 0
    static Nav(q, y, lw, paso, ancha) {
        P := Tema.P, on := this.vista = q[1], id := "n." q[1]
        this.Fondo(id, 8, y, lw - 16, paso - 3, 6)
        Gfx.Icono(q[3], 19, y + (paso - 3 - 18) / 2, 18, on ? P.acento : P.texto2, 1.45)
        if ancha
            Gfx.Texto(q[2], 48, y - 1, lw - 60, paso - 3, 14, on ? P.texto : P.texto2)
        if (q[1] = "ajus" && Actualiza.est = "hay")
            Gfx.Punto(35, y + 8, 4, P.acento)
        this.Hit(id, 8, y, lw - 16, paso, ObjBindMethod(this, "Ir", q[1]))
    }

    ; ── Vista: básica y científica ─────────────────────────────────────
    static Tam(t, w, mx, mn, f) {                           ; tamaño de letra que entra en el ancho
        k := Gfx.Mide(t, 20, f)
        return k ? Max(mn, Min(mx, Floor(20 * (w - 6) / k))) : mx
    }
    static VCalc(x, y, w, h) {
        P := Tema.P, ci := this.vista = "cient", e := this.ed, dh := Max(128, Min(190, h * 0.25))
        this.Hit("zpant", x, y, w, dh + 30)
        ; pantalla
        Gfx.Texto(this.justo ? this.previa " =" : "", x + 8, y + 10, w - 16, 24, 14, P.texto3, 2, "n", true)
        yb := y + 34, hb := dh - 68
        if this.justo {
            t := Motor.Fmt(this.justoV)
            if (e.a = e.c) {
                tm := this.Tam(t, w - 16, Min(52, hb), 18, "l")
                e.ox := 0, Gfx.Texto(t, x + 8, yb, w - 16, hb, tm, P.texto, 2, "l")
                this.Hit("pant", x, yb, w, hb, 0, ObjBindMethod(this, "PantBaja"), true)
            } else
                this.Pant(e, x, yb, w, hb)
        } else
            this.Pant(e, x, yb, w, hb)
        if (this.error != "")
            Gfx.Texto(this.error, x + 8, yb + hb, w - 16, 28, 15, P.peligro, 2)
        else if !this.justo {
            v := this.Vivo()
            if (v != "" && (t := Motor.Fmt(v)) != e.t && Motor.Fmt(v, false) != e.t)
                Gfx.Texto("= " t, x + 8, yb + hb, w - 16, 28, 18, P.texto2, 2, "n", true)
        }
        ; fila de memoria y opciones
        ym := y + dh, xm := x
        for k in ["MC", "MR", "M+", "M-", "MS"] {
            id := "m" k, ap := A_Index < 3 && !this.hayMem
            this.Fondo(id, xm, ym, 40, 28, 5)
            Gfx.Texto(k, xm, ym - 1, 40, 28, 12.5, ap ? P.texto3 : P.texto2, 1)
            this.Hit(id, xm, ym, 40, 28, ObjBindMethod(this, "Cmd", k)), xm += 42
        }
        xd := x + w
        if ci {
            for q in [["Funciones", "MenuFun"], ["Constantes", "MenuCon"]] {
                aw := Gfx.Mide(q[1], 12.5) + 36, xd -= aw
                this.Fondo("o" q[2], xd, ym, aw, 28, 5), Gfx.Texto(q[1], xd + 11, ym - 1, aw, 28, 12.5, P.texto2)
                Gfx.Icono("abajo", xd + aw - 22, ym + 7, 14, P.texto3, 1.4)
                this.Hit("o" q[2], xd, ym, aw, 28, ObjBindMethod(this, q[2], xd, ym, aw)), xd -= 4
            }
            t := Motor.ang = "DEG" ? "Grados" : Motor.ang = "RAD" ? "Radianes" : "Gradianes"
            aw := Gfx.Mide(t, 12.5, "s") + 24, xd -= aw
            if (xd > xm)
                this.Fondo("oang", xd, ym, aw, 28, 5, P.acento2), Gfx.Texto(t, xd, ym - 1, aw, 28, 12.5, P.acento, 1, "s"), this.Hit("oang", xd, ym, aw, 28, ObjBindMethod(this, "Cmd", "ang"))
        }
        this.Teclas(ci ? this.TecCient() : this.tecBas, x, ym + 34, w, y + h - ym - 34, "Pulsa")
    }
    static Pant(e, x, y, w, h) {
        tm := this.Tam(e.t, w - 20, Min(44, h - 6), 24, "l")
        this.Hit("pant", x, y, w, h, 0, ObjBindMethod(this, "PantBaja"), true)
        if (e.t = "")
            Gfx.Texto("0", x + 8, y, w - 18, h, tm, Tema.P.texto3, 2, "l")
        e.Dibuja(x + 8, y, w - 16, h, tm, "l", Tema.P.texto, true, true)
    }
    static PantBaja(x, y, doble) {
        e := this.EdAct()
        if (this.justo || this.progJusto) && !doble
            this.Suelta(), e.c := e.a := StrLen(e.t)
        else
            this.TomaTexto(e, x, doble)
        this.parpadeo := true
    }
    ; tecla: [etiqueta, acción, tipo, estilo]   tipo "c" = comando.  estilo: n número, f función, a acento
    static tecBas := [[["%", "%", "p", "f"], ["CE", "CE", "c", "f"], ["C", "C", "c", "f"], ["⌫", "⌫", "c", "f"]]
        , [["1/x", "⁻¹", "p", "f"], ["x²", "²", "p", "f"], ["√x", "√(", "f", "f"], ["÷", "÷", "o", "f"]]
        , [["7"], ["8"], ["9"], ["×", "×", "o", "f"]], [["4"], ["5"], ["6"], ["-", "-", "o", "f"]]
        , [["1"], ["2"], ["3"], ["+", "+", "o", "f"]], [["±", "±", "c", "n"], ["0"], ["dec"], ["=", "=", "c", "a"]]]
    static TecCient() {
        s := this.segunda, h := this.hiper ? "h" : "", i := s ? "a" : "", u := s ? "⁻¹" : ""
        T := (n) => [n h u, i n h "(", "f", "f"]
        return [[["2ⁿᵈ", "2nd", "c", s ? "a" : "f"], ["π", "π", "n", "f"], ["e", "e", "n", "f"], ["Ans", "Ans", "n", "f"], ["(", "(", "n", "f"], [")", ")", "n", "f"], ["C", "C", "c", "f"], ["⌫", "⌫", "c", "f"]]
            , [T("sen"), T("cos"), T("tan"), ["hyp", "hyp", "c", h ? "a" : "f"], ["mod", " mod ", "o", "f"], ["%", "%", "p", "f"], ["EXP", "E", "x", "f"], ["÷", "÷", "o", "f"]]
            , [s ? ["x³", "³", "p", "f"] : ["x²", "²", "p", "f"], ["xʸ", "^", "o", "f"], ["1/x", "⁻¹", "p", "f"], s ? ["signo", "signo(", "f", "f"] : ["|x|", "abs(", "f", "f"], ["7"], ["8"], ["9"], ["×", "×", "o", "f"]]
            , [s ? ["∛x", "∛(", "f", "f"] : ["√x", "√(", "f", "f"], ["ʸ√x", "raizn(", "n", "f"], s ? ["techo", "techo(", "f", "f"] : ["piso", "piso(", "f", "f"], ["azar", "azar()", "n", "f"], ["4"], ["5"], ["6"], ["-", "-", "o", "f"]]
            , [s ? ["log₂", "log2(", "f", "f"] : ["log", "log(", "f", "f"], ["ln", "ln(", "f", "f"], ["logₐ", "logb(", "n", "f"], ["`;", "`;", "n", "f"], ["1"], ["2"], ["3"], ["+", "+", "o", "f"]]
            , [s ? ["2ˣ", "2^(", "n", "f"] : ["10ˣ", "10^(", "n", "f"], ["eˣ", "e^(", "n", "f"], ["n!", "!", "p", "f"], s ? ["nPr", " nPr ", "o", "f"] : ["nCr", " nCr ", "o", "f"], ["±", "±", "c", "n"], ["0"], ["dec"], ["=", "=", "c", "a"]]]
    }
    static Teclas(T, x, y, w, h, met) {
        P := Tema.P, g := 5, nf := T.Length, ah := (h - g * (nf - 1)) / nf
        for fila in T {
            yf := y + (A_Index - 1) * (ah + g), nc := fila.Length, aw := (w - g * (nc - 1)) / nc
            for k in fila {
                xk := x + (A_Index - 1) * (aw + g), t := k[1], es := k.Length > 3 ? k[4] : "n", id := met "." t
                if Gfx.Fuera(xk, yf, aw, ah)
                    continue
                if (t = "dec")
                    t := Motor.coma ? "," : "."
                ina := es = "x"
                this.Fondo(id, xk, yf, aw, ah, 7, ina ? 0 : es = "a" ? P.acento : es = "n" ? P.num : P.fun)
                Gfx.Borde(xk, yf, aw, ah, 7, P.borde)
                c := ina ? P.texto3 : es = "a" ? P.enAcento : P.texto
                if (t = "⌫")
                    Gfx.Icono("atras", xk + aw / 2 - 10, yf + ah / 2 - 10, 20, c, 1.5)
                else
                    Gfx.Texto(t, xk, yf - 1, aw, ah, es = "n" || StrLen(t) = 1 ? 20 : Min(16, aw / 3), c, 1, es = "n" || es = "a" ? "s" : "n")
                if !ina
                    this.Hit(id, xk, yf, aw, ah, ObjBindMethod(this, met, k))
            }
        }
    }
    static Pulsa(k) {
        if (k.Length < 2)
            this.Mete(k[1] = "dec" ? (Motor.coma ? "," : ".") : k[1], "n")
        else if (k[3] = "c")
            this.Cmd(k[2])
        else if (k[3] = "x") {                              ; EXP: notación científica
            if RegExMatch(this.ed.Izq, "\d$")
                this.justo := false, this.ed.Mete("E")
            else
                this.Mete("1E", "n")
        } else if (this.justo && k[3] = "n" && SubStr(k[2], -1) = "(" && RegExMatch(k[2], "^(10|2|e)\^")) {
            t := this.ed.t, this.justo := false, this.ed.Pon(k[2] t ")")
        } else
            this.Mete(k[2], k[3])
    }
    static funs := [["asen, acos, atan…  (con 2ⁿᵈ)", ""], ["redondear(x`; decimales)", "redondear("], ["frac(x)  parte decimal", "frac("], ["mcd(a`; b)  máximo común divisor", "mcd("], ["mcm(a`; b)  mínimo común múltiplo", "mcm("]
        , ["min(a`; b`; …)", "min("], ["max(a`; b`; …)", "max("], ["prom(a`; b`; …)  promedio", "prom("], ["suma(a`; b`; …)", "suma("], ["gamma(x)", "gamma("], ["azar(desde`; hasta)  entero", "azar("]
        , ["grados(rad)  a grados", "grados("], ["radianes(°)  a radianes", "radianes("], ["raizn(índice`; x)", "raizn("], ["logb(x`; base)", "logb("]]
    static cons := [["φ  número áureo", "φ"], ["τ  2π", "τ"], ["c  velocidad de la luz (m/s)", "299792458"], ["g  gravedad estándar (m/s²)", "9.80665"], ["G  gravitación (N·m²/kg²)", "6.6743E-11"]
        , ["h  Planck (J·s)", "6.62607015E-34"], ["k  Boltzmann (J/K)", "1.380649E-23"], ["Nₐ  Avogadro (1/mol)", "6.02214076E23"], ["R  gases (J/mol·K)", "8.31446261815324"], ["qₑ  carga elemental (C)", "1.602176634E-19"]
        , ["mₑ  masa del electrón (kg)", "9.1093837139E-31"], ["mₚ  masa del protón (kg)", "1.67262192595E-27"], ["ε₀  permitividad (F/m)", "8.8541878188E-12"], ["atm  atmósfera (Pa)", "101325"]]
    static MenuFun(x, y, w) => this.Menu("mfun", this.funs, x, y, w, "f")
    static MenuCon(x, y, w) => this.Menu("mcon", this.cons, x, y, w, "n")
    static Menu(id, L, x, y, w, tp) {
        r := []
        for q in L
            if (q[2] != "")
                r.Push(q[1])
        this.PopAbre(id, x, y, w, 28, r, 0, ObjBindMethod(this, "MenuPon", L, tp))
    }
    static MenuPon(L, tp, i) {
        for q in L {
            if (q[2] = "")
                continue
            if (--i = 0)
                return this.Mete(tp = "n" && Motor.coma ? StrReplace(q[2], ".", ",") : q[2], RegExMatch(q[2], "^(mcd|mcm|min|max|prom|suma|raizn|logb|azar|redondear)") ? "n" : tp)
        }
    }

    ; ── Historial ──────────────────────────────────────────────────────
    static VHist(x, y, w, h) {
        P := Tema.P, n := this.hist.Length
        Gfx.Linea(x, y + 14, x, y + h - 14, P.divisor)
        Gfx.Texto("Historial", x + 18, y + 10, 150, 30, 14, P.texto, 0, "s")
        if n
            this.BIcono("h.borra", x + w - 44, y + 10, 30, 30, "borra", ObjBindMethod(this, "BorraHist"))
        if !n {
            Gfx.Icono("hist", x + w / 2 - 15, y + h * 0.36, 30, P.texto3, 1.4)
            Gfx.Texto("Todavía no hay cuentas", x, y + h * 0.36 + 38, w, 24, 13, P.texto3, 1)
            return
        }
        yy := this.AbreZona("hist", x + 6, y + 46, w - 8, h - 54), i := n
        while i > 0 {
            q := this.hist[i], id := "h." i
            if (yy > y - 60 && yy < y + h) {
                this.Fondo(id, x + 8, yy, w - 18, 56, 6)
                Gfx.Texto(q.e " =", x + 18, yy + 5, w - 38, 20, 12.5, P.texto3, 2, "n", true)
                t := Motor.Fmt(q.v)
                Gfx.Texto(t, x + 18, yy + 25, w - 38, 26, this.Tam(t, w - 38, 18, 11, "s"), P.texto, 2, "s")
                this.Hit(id, x + 8, yy, w - 18, 56, ObjBindMethod(this, "UsaHist", i), 0, false, ObjBindMethod(this, "CopiaHist", i))
            }
            yy += 58, i--
        }
        this.CierraZona("hist", yy)
    }
    static UsaHist(i) {
        if (i > this.hist.Length)
            return
        q := this.hist[i], this.error := "", this.previa := q.e, this.repite := "", this.PonRes(q.v)
    }
    static CopiaHist(i) => i > this.hist.Length ? 0 : this.CopiaT(Motor.Fmt(this.hist[i].v, false))
    static BorraHist() {
        this.hist := [], this.Aviso("Historial borrado")
    }

    ; ── Vista: programador ─────────────────────────────────────────────
    static VProg(x, y, w, h) {
        P := Tema.P, e := this.pe, v := this.PVivo()
        this.Pant(e, x, y + 8, w, 54)
        Gfx.Texto(this.progErr, x + 8, y + 58, w - 16, 20, 14, P.peligro, 2)
        yy := y + 80
        for q in [["HEX", 16], ["DEC", 10], ["OCT", 8], ["BIN", 2]] {
            id := "pb" q[2], on := Prog.sis = q[2]
            this.Fondo(id, x, yy, w, 27, 5, on ? P.acento2 : 0)
            if on
                Gfx.Caja(x, yy + 6, 3, 15, 1.5, P.acento)
            Gfx.Texto(q[1], x + 14, yy - 1, 50, 27, 12.5, on ? P.acento : P.texto3, 0, "s")
            t := Prog.Bonito(v, q[2])
            Gfx.Texto(t, x + 60, yy - 1, w - 70, 27, this.Tam(t, w - 74, 14, 8, "m"), on ? P.texto : P.texto2, 0, "m")
            this.Hit(id, x, yy, w, 27, ObjBindMethod(this, "PBase", q[2]), 0, false, ObjBindMethod(this, "CopiaT", Prog.Txt(v, q[2])))
            yy += 28
        }
        ; tablero de bits: clic para cambiar cada bit
        yy += 6, nb := Prog.bits, por := w > 560 ? 32 : 16, filas := Ceil(nb / por), nc := Min(por, nb)
        cw := Min(26, (w - (nc // 4 - 1) * 7) / nc), i := nb - 1
        loop filas {
            xb := x
            loop nc {
                on := (v >> i) & 1, id := "bit" i
                this.Fondo(id, xb, yy, cw - 2, 21, 4, on ? P.acento : P.fun)
                Gfx.Texto(on ? "1" : "0", xb, yy - 0.5, cw - 2, 21, 11.5, on ? P.enAcento : P.texto3, 1, "m")
                this.Hit(id, xb, yy, cw, 21, ObjBindMethod(this, "PBit", i))
                xb += cw + (Mod(i, 4) = 0 ? 7 : 0), i--
            }
            yy += 24
        }
        yy += 6, xb := x
        for q in [["QWORD · 64", 64], ["DWORD · 32", 32], ["WORD · 16", 16], ["BYTE · 8", 8]]
            xb += this.Ficha("pw" q[2], xb, yy, q[1], Prog.bits = q[2], ObjBindMethod(this, "PBits", q[2]), 27) + 6
        yy += 35
        f := (n) => [n, n, "n", InStr("0123456789ABCDEF", n) <= Prog.sis ? "n" : "x"]
        l := (n) => [n, n = "NOT" ? "NOT " : " " n " ", n = "NOT" ? "n" : "o", "f"]
        T := [[f("A"), l("AND"), ["<<", " << ", "o", "f"], [">>", " >> ", "o", "f"], ["AC", "AC", "c", "f"], ["⌫", "⌫", "c", "f"]]
            , [f("B"), l("OR"), ["(", "(", "n", "f"], [")", ")", "n", "f"], ["mod", " mod ", "o", "f"], ["÷", "÷", "o", "f"]]
            , [f("C"), l("XOR"), f("7"), f("8"), f("9"), ["×", "×", "o", "f"]]
            , [f("D"), l("NOT"), f("4"), f("5"), f("6"), ["-", "-", "o", "f"]]
            , [f("E"), l("NAND"), f("1"), f("2"), f("3"), ["+", "+", "o", "f"]]
            , [f("F"), l("NOR"), ["±", "±", "c", "f"], f("0"), l("ROL"), ["=", "=", "c", "a"]]]
        this.Teclas(T, x, yy, w, y + h - yy, "PPulsa")
    }
    static PPulsa(k) {
        if (k[3] = "c")
            this.PCmd(k[2])
        else
            this.PMete(k[2], k[3] = "o")
    }

    ; ── Vista: gráficas ────────────────────────────────────────────────
    static VGraf(x, y, w, h) {
        P := Tema.P, y += 14, cw := (w - 12) / 2, nd := [], msj := ""
        loop 4 {
            i := A_Index, cx := x + Mod(i - 1, 2) * (cw + 12), cy := y + (i - 1) // 2 * 42, id := "g" i, t := this.eds[id].t, n := 0, mal := false
            if (Trim(t) != "") {
                t := RegExReplace(t, "i)^\s*(y|f\(x\))\s*=")
                kp := t "|" Motor.ans "|" Motor.coma
                if !this.gParse.Has(kp) {
                    if (this.gParse.Count > 60)
                        this.gParse.Clear()
                    try this.gParse[kp] := Motor.Parse(t)
                    catch Error as er
                        this.gParse[kp] := er.Message
                }
                n := this.gParse[kp]
                if !IsObject(n) {
                    mal := true
                    if (this.foco != id)
                        msj := "Función " i ": " n
                    n := 0
                }
            }
            nd.Push(n)
            Gfx.Punto(cx + 9, cy + 18, 5, P.series[i])
            Gfx.Texto("y =", cx + 22, cy - 1, 30, 36, 14, P.texto3)
            this.Campo(id, cx + 50, cy, cw - 50, 36, false, mal && this.foco != id)
        }
        y0 := y + 92, gh := h - 106, this.gr := {x: x, y: y0, w: w, h: gh}, G := this.gv, this.gNodos := nd
        if !G.u
            G.u := 20 / w
        if Gfx.Fuera(x, y0, w, gh)                          ; se está redibujando otra cosa (el cursor de un campo, por ejemplo)
            return
        Gfx.Caja(x, y0, w, gh, 8, P.campo)
        this.Clip(x, y0, w, gh)
        mx := x + w / 2, my := y0 + gh / 2, X2 := (q) => mx + (q - G.cx) / G.u, Y2 := (q) => my - (q - G.cy) / G.u
        ; cuadrícula
        k := 10 ** Floor(Log(G.u * 80)), paso := G.u * 80 / k, paso := (paso <= 1 ? 1 : paso <= 2 ? 2 : paso <= 5 ? 5 : 10) * k
        ex := Max(x + 4, Min(x + w - 4, X2(0))), ey := Max(y0 + 2, Min(y0 + gh - 20, Y2(0)))
        q := Ceil((G.cx - w / 2 * G.u) / paso)
        while ((v := q++ * paso) <= G.cx + w / 2 * G.u) {
            p1 := X2(v), Gfx.Linea(p1, y0, p1, y0 + gh, P.divisor)
            if (q != 1 && p1 > x + 16 && p1 < x + w - 16)
                Gfx.Texto(Motor.Fmt(Float(Format("{:.10f}", v)), false, "Auto"), p1 - 40, ey + 3, 80, 16, 11, P.texto3, 1)
        }
        q := Ceil((G.cy - gh / 2 * G.u) / paso)
        while ((v := q++ * paso) <= G.cy + gh / 2 * G.u) {
            p1 := Y2(v), Gfx.Linea(x, p1, x + w, p1, P.divisor)
            if (q != 1) {
                t := Motor.Fmt(Float(Format("{:.10f}", v)), false, "Auto"), an := Gfx.Mide(t, 11)
                Gfx.Texto(t, ex + 6 + an > x + w - 4 ? ex - 6 - an : ex + 6, p1 - 8, an + 4, 16, 11, P.texto3)
            }
        }
        Gfx.Linea(X2(0), y0, X2(0), y0 + gh, P.texto3), Gfx.Linea(x, Y2(0), x + w, Y2(0), P.texto3)
        ; curvas (los ángulos van en radianes)
        a0 := Motor.ang, Motor.ang := "RAD"
        for n in nd {
            if !n
                continue
            this.Curvas(A_Index, n, mx, my, w, gh)
        }
        Motor.ang := a0
        this.Hit("graf", x, y0, w, gh, 0, ObjBindMethod(this, "GrafBaja"))
        for q in [["g+", "mas", () => this.Zoom(0.7)], ["g-", "menos", () => this.Zoom(1 / 0.7)], ["g0", "casa", () => this.gv := {cx: 0, cy: 0, u: 0}]] {
            Gfx.Caja(x + w - 42, y0 + 8 + (A_Index - 1) * 36, 34, 32, 6, P.tarjeta)
            this.BIcono(q[1], x + w - 42, y0 + 8 + (A_Index - 1) * 36, 34, 32, q[2], q[3])
        }
        if (msj != "")
            Gfx.Texto(msj, x + 12, y0 + gh - 28, w - 24, 24, 13, P.peligro)
        this.ClipFin(), Gfx.Borde(x, y0, w, gh, 8, P.borde)
        ; guarda la gráfica terminada: al mover el mouse se repone de acá en lugar de redibujarla
        this.fotoOk := x >= Gfx.x1 && y0 >= Gfx.y1 && x + w <= Gfx.x2 && y0 + gh <= Gfx.y2 && !this.pop
        if this.fotoOk {
            if (this.fotoW != Gfx.w || this.fotoH != Gfx.h) {
                if this.fotoDc
                    DllCall("DeleteDC", "ptr", this.fotoDc), DllCall("DeleteObject", "ptr", this.fotoBm)
                this.fotoDc := Gfx.Seccion(Gfx.w, Gfx.h, &hb, &bt), this.fotoBm := hb, this.fotoW := Gfx.w, this.fotoH := Gfx.h
            }
            Gfx.Trae(this.fotoDc, [x, y0, w, gh], true)
            if (this.gMouse && !this.arrastre)
                this.PintaLectura()
        }
    }
    static Lectura() {
        r := this.gr, Gfx.Trae(this.fotoDc, [r.x, r.y, r.w, r.h])
        if (this.gMouse && !this.arrastre && !this.pop)
            this.PintaLectura()
    }
    static PintaLectura() {
        P := Tema.P, G := this.gv, r := this.gr, x := r.x, y0 := r.y, w := r.w, gh := r.h, nd := this.gNodos
        mx := x + w / 2, my := y0 + gh / 2, X2 := (q) => mx + (q - G.cx) / G.u, Y2 := (q) => my - (q - G.cy) / G.u
        a0 := Motor.ang, Motor.ang := "RAD", Gfx.Recorte(x, y0, w, gh)
        vx := G.cx + (this.mx - mx) * G.u, vx := Round(vx, Max(0, Min(12, Ceil(-Log(G.u))))) + 0, xm := X2(vx), L := [["x", vx, P.texto2]]
        Gfx.Linea(xm, y0, xm, y0 + gh, P.texto3)
        for n in nd
            if n
                try {
                    vy := Motor.Fin(Motor.Ev(n, vx)), py := Y2(vy)
                    L.Push(["y", vy, P.series[A_Index]])
                    if (py > y0 && py < y0 + gh)
                        Gfx.Punto(xm, py, 5, P.series[A_Index]), Gfx.Punto(xm, py, 2, P.tarjeta)
                }
        bw := 0
        for q in L
            q[2] := q[1] " = " Motor.Fmt(Calculos.Cif(q[2]), true, "Auto"), bw := Max(bw, Gfx.Mide(q[2], 13) + 36)
        bx := xm + 14 + bw > x + w ? xm - 14 - bw : xm + 14, bh := L.Length * 22 + 12, by := Max(y0 + 6, Min(y0 + gh - bh - 6, this.my - bh - 10))
        Gfx.Caja(bx, by, bw, bh, 7, P.tarjeta), Gfx.Borde(bx, by, bw, bh, 7, P.borde)
        for q in L
            Gfx.Punto(bx + 14, by + 17 + (A_Index - 1) * 22, 3.5, q[3]), Gfx.Texto(q[2], bx + 25, by + 5 + (A_Index - 1) * 22, bw, 22, 13, P.texto)
        Motor.ang := a0, Gfx.SinRecorte()
    }
    ; Las curvas se calculan por tramos fijos de 64 pasos, relativos a un ancla. Al arrastrar solo se
    ; corre el dibujo y se calculan los tramos que entran por el borde.
    static Curvas(i, n, mx, my, w, h) {
        static PASO := 2, TRAMO := 64
        G := this.gv, k := this.eds["g" i].t "|" G.u "|" Motor.ans "|" Motor.coma "|" Gfx.esc
        c := this.gCache.Get(i, 0)
        if (!c || c.k !== k || Abs(G.cx - c.x) / G.u > 30000 || Abs(G.cy - c.y) / G.u > 30000)
            c := this.gCache[i] := {k: k, x: G.cx, y: G.cy, t: Map()}
        dx := (G.cx - c.x) / G.u, dy := (G.cy - c.y) / G.u  ; cuánto se corrió la vista desde el ancla
        j := Floor((dx - w / 2) / (PASO * TRAMO)), fin := Floor((dx + w / 2) / (PASO * TRAMO))
        if (c.t.Count > 400)
            c.t.Clear()
        DllCall("gdiplus\GdipTranslateWorldTransform", "ptr", Gfx.g, "float", mx - dx, "float", my + dy, "int", 0)
        lap := Gfx.Lapiz(Tema.P.series[i], 2.2)
        while (j <= fin) {
            if !c.t.Has(j)
                c.t[j] := this.Tramo(n, c, j * TRAMO * PASO, PASO, TRAMO)
            for s in c.t[j]
                DllCall("gdiplus\GdipDrawLines", "ptr", Gfx.g, "ptr", lap, "ptr", s, "int", s.Size // 8)
            j++
        }
        DllCall("gdiplus\GdipTranslateWorldTransform", "ptr", Gfx.g, "float", dx - mx, "float", -my - dy, "int", 0)
    }
    static Tramo(n, c, x0, paso, cant) {                    ; devuelve los pedazos continuos como listas de puntos
        u := this.gv.u, r := [], b := Buffer((cant + 1) * 8), q := 0, ant := ""
        loop cant + 1 {
            px := x0 + (A_Index - 1) * paso, py := ""
            try {
                v := Motor.Ev(n, c.x + px * u)
                if (v = v && Abs(v) < 1e300)
                    py := (c.y - v) / u, py := py > 1e5 ? 1e5 : py < -1e5 ? -1e5 : py
            }
            if (py = "" || (ant != "" && Abs(py - ant) > 400 && this.Salta(n, c.x + (px - paso) * u, c.x + px * u)))
                this.Pedazo(r, b, q), q := 0
            if (py != "")
                NumPut("float", px, "float", py, b, q * 8), q++
            ant := py
        }
        this.Pedazo(r, b, q)
        return r
    }
    static Pedazo(r, b, q) {
        if (q < 2)
            return
        s := Buffer(q * 8), DllCall("RtlMoveMemory", "ptr", s, "ptr", b, "ptr", q * 8), r.Push(s)
    }
    static Salta(n, a, b) {                                 ; ¿hay una asíntota o salto entre a y b?
        try {
            ya := Motor.Ev(n, a), yb := Motor.Ev(n, b)
            loop 30 {
                m := (a + b) / 2, y := Motor.Ev(n, m)
                if Abs(y - ya) > Abs(y - yb)
                    b := m, yb := y
                else
                    a := m, ya := y
            }
            return Abs(yb - ya) > 1e-3 * (Abs(ya) + Abs(yb) + 1e-9)
        }
        return true
    }
    static GrafBaja(x, y, doble) {
        G := this.gv, c0 := G.cx, d0 := G.cy, this.foco := ""
        mv(mx, my) {
            G.cx := c0 - (mx - x) * G.u, G.cy := d0 + (my - y) * G.u
        }
        this.arrastre := mv
    }
    static Zoom(f, px := "", py := "") {
        G := this.gv, q := this.gr, u := Max(1e-9, Min(1e9, G.u * f))
        if (px = "")
            px := q.x + q.w / 2, py := q.y + q.h / 2
        dx := px - q.x - q.w / 2, dy := py - q.y - q.h / 2
        G.cx += dx * (G.u - u), G.cy -= dy * (G.u - u), G.u := u
    }

    ; ── Vista: conversor ───────────────────────────────────────────────
    static cu := Map("Longitud", [4, 8], "Masa", [3, 6], "Temperatura", [1, 2], "Superficie", [2, 6], "Volumen", [2, 10], "Velocidad", [2, 3], "Tiempo", [4, 3], "Datos", [5, 9], "Energía", [6, 6], "Potencia", [2, 4], "Presión", [6, 4], "Ángulo", [1, 2], "Consumo", [1, 2], "Fuerza", [3, 1], "Torque", [2, 1], "Caudal", [2, 4], "Densidad", [2, 1], "Frecuencia", [5, 1])
    static cat := 1
    static PonCat(i) {
        this.cat := i, this.scr["conv"] := 0
    }
    static PonUni(j, i) {
        c := this.cu[Unidades.cat[this.cat]]
        if (c[3 - j] = i)
            c[3 - j] := c[j]
        c[j] := i
    }
    static Titulo(t, sub, x, y) {
        Gfx.Texto(t, x, y + 16, 500, 32, 22, Tema.P.texto, 0, "s")
        Gfx.Texto(sub, x, y + 48, 900, 20, 13, Tema.P.texto3)
        return y + 78
    }
    static VConv(x, y, w, h) {
        P := Tema.P, nom := Unidades.cat[this.cat], U := Unidades.u[nom], c := this.cu[nom], xi := x + 24, wi := w - 48
        if (nom = "Energía" && c[2] = c[1])
            c[2] := 4
        yy := this.AbreZona("conv", x, y, w - 2, h - 2)
        yy := this.Titulo("Conversor", "Escribí un valor o una cuenta. Clic en un resultado para copiarlo.", xi, yy)
        yy := this.Fichas("cc", xi, yy, wi, Unidades.cat, this.cat, "PonCat") + 18
        L := []
        for q in U
            L.Push(q[1] " (" q[2] ")")
        v := "", er := ""
        try v := Motor.Val(this.eds["cv"].t), r := Motor.Fin(Unidades.Conv(nom, v, c[1], c[2]))
        catch Error as ex
            v := "", er := ex.Extra = "calc" ? ex.Message : "No se puede calcular"
        cw := (wi - 56) / 2
        Gfx.Caja(xi, yy, wi, 118, 8, P.fun), Gfx.Borde(xi, yy, wi, 118, 8, P.borde)
        this.Campo("cv", xi + 14, yy + 14, cw - 14, 42)
        this.Combo("cu1", xi + 14, yy + 66, cw - 14, 36, L, c[1], ObjBindMethod(this, "PonUni", 1))
        this.BIcono("cambia", xi + cw + 11, yy + 42, 34, 34, "conv", ObjBindMethod(this, "Cambia"), false, 18)
        x2 := xi + cw + 56
        if (v = "")
            Gfx.Texto(er, x2, yy + 14, cw - 14, 42, 14, P.peligro, 0, "n", true)
        else {
            t := Motor.Fmt(Calculos.Sig(r)) " " U[c[2]][2]
            Gfx.Texto(t, x2, yy + 14, cw - 14, 42, this.Tam(t, cw - 14, 24, 12, "s"), P.acento, 0, "s")
            this.Hit("cr", x2, yy + 14, cw - 14, 42, ObjBindMethod(this, "CopiaT", Motor.Fmt(Calculos.Sig(r), false)))
        }
        this.Combo("cu2", x2, yy + 66, cw - 14, 36, L, c[2], ObjBindMethod(this, "PonUni", 2))
        yy += 134
        if (v != "") {
            Gfx.Texto("En todas las unidades", xi, yy, 300, 24, 13, P.texto3, 0, "s"), yy += 28, cn := wi > 620 ? 2 : 1, cw := (wi - 12 * (cn - 1)) / cn
            for q in U {
                cx := xi + Mod(A_Index - 1, cn) * (cw + 12), cy := yy + (A_Index - 1) // cn * 40, id := "cl" A_Index
                try t := Motor.Fmt(Calculos.Sig(Unidades.Conv(nom, v, c[1], A_Index)))
                catch
                    t := "-"
                this.Fondo(id, cx, cy, cw, 36, 6, A_Index = c[2] ? P.acento2 : P.fun)
                Gfx.Texto(q[1], cx + 12, cy, cw * 0.45, 35, 13.5, P.texto2)
                Gfx.Texto(t " " q[2], cx + cw * 0.42, cy, cw * 0.58 - 12, 35, 14, P.texto, 2, "n", true)
                this.Hit(id, cx, cy, cw, 36, ObjBindMethod(this, "CopiaT", StrReplace(t, Motor.coma ? "." : ",")))
            }
            yy += Ceil(U.Length / cn) * 40
        }
        this.CierraZona("conv", yy + 16)
    }
    static Cambia() {
        c := this.cu[Unidades.cat[this.cat]], t := c[1], c[1] := c[2], c[2] := t
    }

    ; ── Vista: monedas ─────────────────────────────────────────────────
    static PonMon(j, i) {
        o := j = 1 ? Moneda.a : Moneda.de
        if (o = i)                                          ; eligió la misma de los dos lados: las intercambia
            return this.CambiaMon()
        if (j = 1)
            Moneda.de := i
        else
            Moneda.a := i
    }
    static CambiaMon() {
        t := Moneda.de, Moneda.de := Moneda.a, Moneda.a := t
    }
    static VMon(x, y, w, h) {
        P := Tema.P, xi := x + 24, wi := w - 48, N := Moneda.nom, de := Moneda.de, a := Moneda.a
        yy := this.AbreZona("mon", x, y, w - 2, h - 2)
        yy := this.Titulo("Monedas", Moneda.estado != "" ? Moneda.estado : Moneda.fecha != "" ? "Actualizado el " Moneda.fecha "  ·  DolarApi, Bluelytics y ExchangeRate-API (exchangerate-api.com)" : "Tocá «Actualizar» para traer las cotizaciones de internet", xi, yy)
        v := "", er := ""
        try v := Motor.Val(this.eds["mv"].t), r := Moneda.q.Count ? Motor.Fin(Moneda.Conv(v, de, a)) : Motor.Falla("Todavía no hay cotizaciones")
        catch Error as ex
            v := "", er := ex.Extra = "calc" ? ex.Message : "No se puede calcular"
        cw := (wi - 56) / 2, x2 := xi + cw + 56
        Gfx.Caja(xi, yy, wi, 118, 8, P.fun), Gfx.Borde(xi, yy, wi, 118, 8, P.borde)
        this.Campo("mv", xi + 14, yy + 14, cw - 14, 42)
        this.Combo("mo1", xi + 14, yy + 66, cw - 14, 36, N, de, ObjBindMethod(this, "PonMon", 1))
        this.BIcono("mcambia", xi + cw + 11, yy + 42, 34, 34, "conv", ObjBindMethod(this, "CambiaMon"), false, 18)
        if (v = "")
            Gfx.Texto(er, x2, yy + 14, cw - 14, 42, 14, P.peligro, 0, "n", true)
        else {
            t := this.Plata(r)
            Gfx.Texto(t, x2, yy + 14, cw - 14, 42, this.Tam(t, cw - 14, 26, 12, "s"), P.acento, 0, "s")
            this.Hit("mr", x2, yy + 14, cw - 14, 42, ObjBindMethod(this, "CopiaT", Motor.Fmt(Round(r, 2) + 0, false)))
        }
        this.Combo("mo2", x2, yy + 66, cw - 14, 36, N, a, ObjBindMethod(this, "PonMon", 2))
        yy += 130
        t := Moneda.ped.Length ? "Consultando…" : "Actualizar", bw := Gfx.Mide(t, 13.5, "s") + 36
        this.Fondo("mact", xi, yy, bw, 32, 6, P.acento), Gfx.Texto(t, xi, yy - 1, bw, 32, 13.5, P.enAcento, 1, "s"), this.Hit("mact", xi, yy, bw, 32, ObjBindMethod(Moneda, "Trae"))
        if (v != "" && de != a)
            Gfx.Texto("1 " N[de] " = " this.Plata(Moneda.Conv(1, de, a)) " " N[a] "    ·    1 " N[a] " = " this.Plata(Moneda.Conv(1, a, de)) " " N[de], xi + bw + 16, yy, wi - bw - 16, 32, 13, P.texto2, 0, "n", true)
        yy += 46
        if !Moneda.q.Count {
            this.CierraZona("mon", yy)
            return
        }
        cn := wi > 760 ? 3 : 2, cw := (wi - 12 * (cn - 1)) / cn, i := 0
        Gfx.Texto("El dólar hoy, en pesos", xi, yy, 300, 24, 13, P.texto3, 0, "s"), yy += 28
        for k in Moneda.cod {
            if (!Moneda.q.Has(k) || !(Moneda.q[k] is Array))
                continue
            z := Moneda.q[k], cx := xi + Mod(i, cn) * (cw + 12), cy := yy + i // cn * 70, id := "md" A_Index, i++
            this.Fondo(id, cx, cy, cw, 62, 7, a = A_Index || de = A_Index ? P.acento2 : P.fun), Gfx.Borde(cx, cy, cw, 62, 7, P.borde)
            Gfx.Texto(N[A_Index], cx + 12, cy + 6, cw - 24, 22, 13.5, P.texto, 0, "s")
            Gfx.Texto("Compra " this.Plata(z[1]) "   Venta " this.Plata(z[2]), cx + 12, cy + 30, cw - 20, 22, 12.5, P.texto2, 0, "n", true)
            this.Hit(id, cx, cy, cw, 62, ObjBindMethod(this, "PonMon", de = 1 ? 2 : 1, A_Index))
        }
        if !i
            Gfx.Texto("Todavía no llegaron. Tocá «Actualizar» para intentarlo de nuevo.", xi, yy, wi, 30, 13, P.texto2), yy += 30
        yy += Ceil(i / cn) * 70 + 8
        if (v != "") {
            Gfx.Texto(Motor.Fmt(v) " " N[de] " en todas las monedas", xi, yy, wi, 24, 13, P.texto3, 0, "s", true), yy += 28, cn := wi > 620 ? 2 : 1, cw := (wi - 12 * (cn - 1)) / cn, i := 0
            for nom in N {
                if (A_Index = de)
                    continue
                try t := this.Plata(Moneda.Conv(v, de, A_Index))
                catch
                    continue
                cx := xi + Mod(i, cn) * (cw + 12), cy := yy + i // cn * 40, id := "ml" A_Index, i++
                this.Fondo(id, cx, cy, cw, 36, 6, A_Index = a ? P.acento2 : P.fun)
                Gfx.Texto(nom, cx + 12, cy, cw * 0.5, 35, 13.5, P.texto2), Gfx.Texto(t, cx + cw * 0.5, cy, cw * 0.5 - 12, 35, 14, P.texto, 2, "n", true)
                this.Hit(id, cx, cy, cw, 36, ObjBindMethod(this, "PonMon", 2, A_Index))
            }
            yy += Ceil(i / cn) * 40
        }
        Gfx.Texto("Los dólares que tenés se toman a precio de compra y los que querés comprar, a precio de venta. Valores orientativos.", xi, yy + 6, wi, 22, 12, P.texto3, 0, "n", true)
        this.CierraZona("mon", yy + 40)
    }
    static Plata(v) => Abs(v) >= 0.1 || v = 0 ? Motor.Sep(Format("{:.2f}", Round(v, 2)), true) : Motor.Fmt(Calculos.Cif(v), true, "Auto")

    ; ── Vista: herramientas (ecuaciones, finanzas, fechas…) ────────────
    static VForm(x, y, w, h) {
        P := Tema.P, D := Calculos.def[this.vista], q := this.Pesta(), xi := x + 24, wi := w - 48, L := []
        yy := this.AbreZona(this.vista, x, y, w - 2, h - 2)
        for z in this.vistas
            if (z[1] = this.vista)
                yy := this.Titulo(z[2], q.ay, xi, yy)
        for z in D
            L.Push(z.n)
        yy := this.Fichas("t", xi, yy, wi, L, this.tab.Get(this.vista, 1), "IrTab") + 18
        nc := q.HasOwnProp("ancho") ? 1 : q.c.Length = 1 ? 1 : wi > 640 ? Min(3, q.c.Length) : 2
        if (q.c.Length = 4 || q.c.Length = 2)
            nc := 2
        if (this.vista = "mat" || this.vista = "est" && q.f = "Regresion")
            nc := wi > 560 ? 2 : 1
        cw := (wi - 28 - 14 * (nc - 1)) / nc, nf := Ceil(q.c.Length / nc), bt := q.HasOwnProp("boton") ? 48 : 0, ch := nf * 66 + 18 + bt
        Gfx.Caja(xi, yy, wi, ch, 8, P.fun), Gfx.Borde(xi, yy, wi, ch, 8, P.borde)
        v := Map(), cl := this.vista "|" this.tab.Get(this.vista, 1) "|" this.ver "|" this.azarN "|" Motor.ang
        for c in q.c {
            cx := xi + 14 + Mod(A_Index - 1, nc) * (cw + 14), cy := yy + 10 + (A_Index - 1) // nc * 66, id := this.Clave(c[1])
            Gfx.Texto(c[2], cx + 2, cy, cw, 20, 12.5, P.texto2)
            if (c.Length > 3)
                this.Combo(id, cx, cy + 22, cw, 36, c[4], this.sel[id], ObjBindMethod(this, "PonSel", id)), v[c[1]] := this.sel[id]
            else
                this.Campo(id, cx, cy + 22, cw, 36), v[c[1]] := this.eds[id].t
            cl .= "|" v[c[1]]
        }
        if bt {
            bw := Gfx.Mide(q.boton, 14, "s") + 44, this.Fondo("azarB", xi + 14, yy + ch - 52, bw, 36, 6, P.acento)
            Gfx.Texto(q.boton, xi + 14, yy + ch - 53, bw, 36, 14, P.enAcento, 1, "s")
            this.Hit("azarB", xi + 14, yy + ch - 52, bw, 36, q.HasOwnProp("acc") ? ObjBindMethod(Moneda, q.acc) : () => this.azarN++)
        }
        yy += ch + 14
        if (!this.cache.Has("k") || this.cache["k"] !== cl) {
            this.cache["k"] := cl, a0 := Motor.ang
            try this.cache["r"] := Calculos.%q.f%(v), this.cache["e"] := ""
            catch Error as er
                this.cache["r"] := [], this.cache["e"] := er.Extra = "calc" ? er.Message : "No se puede calcular con esos datos"
            Motor.ang := a0
        }
        if (this.cache["e"] != "")
            Gfx.Texto(this.cache["e"], xi + 2, yy, wi, 28, 14, P.peligro), yy += 28
        ew := Min(230, wi * 0.36)
        for r in this.cache["r"] {
            g := r.Length > 2 && r[3], rh := g ? 44 : 34, id := "r" A_Index
            if (yy > y - 50 && yy < y + h) {
                this.Fondo(id, xi, yy, wi, rh - 3, 6, g ? P.fun : 0)
                Gfx.Texto(r[1], xi + 14, yy, ew, rh - 4, 13.5, P.texto2, 0, "n", true)
                Gfx.Texto(r[2], xi + 16 + ew, yy, wi - ew - 48, rh - 4, g ? this.Tam(r[2], wi - ew - 48, 19, 12, "s") : this.Tam(r[2], wi - ew - 48, 14, 10, "n"), g ? P.texto : P.texto2, 0, g ? "s" : "n", true)
                if (r.Length > 3)                               ; muestra de color
                    Gfx.Caja(xi + ew - 34, yy + rh / 2 - 12, 34, 20, 5, r[4]), Gfx.Borde(xi + ew - 34, yy + rh / 2 - 12, 34, 20, 5, P.borde)
                if (this.sobre == id)
                    Gfx.Icono("copia", xi + wi - 29, yy + rh / 2 - 9, 15, P.texto3, 1.3)
                this.Hit(id, xi, yy, wi, rh - 3, ObjBindMethod(this, "CopiaT", r[2]))
            }
            yy += rh
        }
        this.CierraZona(this.vista, yy + 16)
    }
    static PonSel(id, i) => this.sel[id] := i

    ; ── Vista: ajustes ─────────────────────────────────────────────────
    static modos := ["Sistema", "Oscuro", "Claro"], decs := ["Automático", "0", "2", "3", "4", "6", "8"], seps := ["Coma  (1.234,56)", "Punto  (1,234.56)"]
    static Ind(L, v) {
        for q in L
            if (q = v)
                return A_Index
        return 1
    }
    static motores := ["Automático", "Windows", "Fondo de pantalla"], intensidades := ["Más transparente", "Normal", "Más opaco"], zooms := [90, 100, 110, 125]
    static VAjus(x, y, w, h) {
        P := Tema.P, xi := x + 24, wi := w - 48
        yy := this.AbreZona("ajus", x, y, w - 2, h - 2)
        yy := this.Titulo("Ajustes", "Los cambios se aplican al instante y quedan guardados.  ·  Versión " this.version, xi, yy) - 4
        F := (t, s, al := 62) => (Gfx.Caja(xi, yy, wi, al, 7, P.fun), Gfx.Borde(xi, yy, wi, al, 7, P.borde), Gfx.Texto(t, xi + 16, yy + 10, wi - 260, 22, 14, P.texto, 0, "n", true), Gfx.Texto(s, xi + 16, yy + 32, wi - 260, 18, 12, P.texto3, 0, "n", true), yy += al + 5, yy - al - 5)
        S := (t) => (Gfx.Texto(t, xi + 2, yy + 6, 300, 24, 13, P.texto2, 0, "s"), yy += 34)
        cx := xi + wi - 214
        AC := () => (S("Actualizaciones"), q := F(Actualiza.Titulo, Actualiza.Detalle), Actualiza.Boton(cx, q + 13, 200), q := F("Buscar actualizaciones automáticamente", Actualiza.DetCada), this.Combo("asac", cx, q + 13, 200, 36, Actualiza.cadaT, Actualiza.Cual, (i) => Actualiza.PonCada(i)))
        AC()                                                ; siempre primero, así el botón no cambia de lugar
        S("Idioma"), q := F("Idioma de los menús y botones", "Language · Idioma"), this.Combo("aidm", cx, q + 13, 200, 36, Lengua.nombres, Lengua.lang = "en" ? 2 : 1, ObjBindMethod(this, "PonIdioma"))
        S("Apariencia")
        q := F("Material de la ventana", Tema.material = "Sólido" ? "Tono liso, sin transparencia" : Tema.plano ? (Tema.material = "Acrílico" && Tema.motor = "Automático" && !Tema.SinTransp() ? "Gris acrílico liso, igual que en rustyfiles" : "Tono liso: tu Windows no está mostrando la transparencia") : Tema.opaco && Tema.material != "Sólido" ? "Tu versión de Windows no lo admite: se usa Sólido" : Tema.falso ? (Papel.Vivo() ? "Vidrio en vivo: se ve lo que hay detrás de la ventana" : "Dibujado por la calculadora con tu fondo de pantalla") : "Dibujado por Windows")
        this.Combo("amat", cx, q + 13, 200, 36, Tema.materiales, this.Ind(Tema.materiales, Tema.material), ObjBindMethod(this, "PonTema", "material", Tema.materiales))
        q := F("Color de fondo", Tema.opaco && Tema.P.oscuro ? "El de cada material, o el gris azulado del tema graphite de rustyfiles" : "Se nota en el tema oscuro y con el fondo liso")
        this.Combo("aton", cx, q + 13, 200, 36, Tema.tonos, this.Ind(Tema.tonos, Tema.tono), ObjBindMethod(this, "PonTema", "tono", Tema.tonos))
        q := F("Origen del efecto", Tema.motor = "Fondo de pantalla" ? "Todos los materiales, menos Sólido, muestran tu fondo desenfocado" : "Automático elige lo mejor para cada material")
        this.Combo("amot", cx, q + 13, 200, 36, this.motores, this.Ind(this.motores, Tema.motor), ObjBindMethod(this, "PonMotor"))
        q := F("Transparencia", Tema.opaco ? "Con este material no cambia nada: el fondo es liso" : "Cuánto se ve lo que hay detrás")
        this.Combo("aint", cx, q + 13, 200, 36, this.intensidades, this.Ind(this.intensidades, Tema.intens), ObjBindMethod(this, "PonTema", "intens", this.intensidades))
        if (Tema.material = "HyperGlass" && !Tema.plano) {   ; HyperGlass: los mismos ajustes que rustyfiles
            this.Combo("avmo", cx, (q := F("Motor del vidrio", Tema.vidrioWin ? Tema.porque : "Propio: todos los ajustes, quieto al arrastrar")) + 13, 200, 36, ["Windows", "Propio"], Tema.vidrioWin ? 1 : 2, (i) => this.PonVidrio("vidrioWin", i = 1))
            if Tema.UsaWindows() {                           ; el desenfoque lo pone Windows: solo se elige el tinte y la capa
                q := F("Configuración de HyperGlass", "Los cambios se ven al instante"), this.BTexto("avre", xi + wi - 214, q + 13, 200, 36, "Restablecer valores", () => this.PonVidrio("todo"))
                for r in [["tinte", "Tinte", "Cuánto tono del tema va encima del vidrio"], ["capa", "Capa de superficie", "Cuánto cubren el vidrio los fondos. Muy baja, cuesta leer"]] {
                    q := F(r[2], r[3]), cl := r[1]                ; ojo: no usar «k», que es la misma variable que K
                    this.Desliza("av" cl, xi + wi - 214, q + 31, 160, Tema.%cl% / 100, this.VidrioFn(cl))
                    Gfx.TextoC(Tema.%cl%, xi + wi - 50, q + 20, 36, 22, 13, P.texto2, 2)
                }
            } else {
                q := F("Ver lo que hay detrás", !Papel.vivoOk ? "Tu Windows no lo permite: se ve el fondo de pantalla" : Tema.vivo ? "En vivo: íconos y ventanas de atrás" : "Solo el fondo de pantalla. La ventana sale en las capturas")
                this.Llave("avvi", xi + wi - 58, q + 20, Tema.vivo && Papel.vivoOk, () => this.PonVidrio("vivo"))
                if Papel.Vivo() {
                    q := F("Configuración de HyperGlass", "Los cambios se ven al instante"), this.BTexto("avre", xi + wi - 214, q + 13, 200, 36, "Restablecer valores", () => this.PonVidrio("todo"))
                    for r in [["escarcha", "Escarcha", "Cuánto se desenfoca. En 0 es transparente"]
                        , ["tinte", "Tinte", "Cuánto tono del tema va encima del vidrio"]
                        , ["refraccion", "Refracción de bordes", "Cuánto desvían los bordes lo de atrás"], ["saturacion", "Saturación de color", "Qué tan intensos se ven los colores"]
                        , ["capa", "Capa de superficie", "Cuánto cubren el vidrio los fondos. Muy baja, cuesta leer"]] {
                        q := F(r[2], r[3]), cl := r[1]                ; ojo: no usar «k», que es la misma variable que K
                        this.Desliza("av" cl, xi + wi - 214, q + 31, 160, Tema.%cl% / 100, this.VidrioFn(cl))
                        Gfx.TextoC(Tema.%cl%, xi + wi - 50, q + 20, 36, 22, 13, P.texto2, 2)
                    }
                    q := F("Sin refracción si está maximizada", "Desactiva la refracción de bordes en las ventanas maximizadas"), this.Llave("avrm", xi + wi - 58, q + 20, Tema.refMax, () => this.PonVidrio("refMax"))
                    q := F("Congelar el vidrio cuando no esté al frente", "Guarda la última imagen y gasta menos"), this.Llave("avco", xi + wi - 58, q + 20, Tema.congela, () => this.PonVidrio("congela"))
                }
            }
        }
        q := F("Tema", "Oscuro, claro o el que use Windows")
        this.Combo("amod", cx, q + 13, 200, 36, this.modos, this.Ind(this.modos, Tema.modo), ObjBindMethod(this, "PonTema", "modo", this.modos))
        q := F("Color de acento", Tema.acento = "Sistema" ? "Sistema (el de Windows)" : Tema.acento)
        px := xi + wi - 14 - Tema.ordenCol.Length * 28
        for n in Tema.ordenCol {
            c := n = "Sistema" ? 0 : 0xFF000000 | Tema.colores[n][P.oscuro ? 1 : 2], id := "ac" n, mx := px + 14
            if c
                Gfx.Punto(mx, q + 31, 9, c)
            else
                Gfx.Aro(mx, q + 31, 8.5, P.texto2, 1.4), Gfx.Texto("A", mx - 9, q + 21, 18, 19, 11, P.texto2, 1, "s")
            if (Tema.acento = n)
                Gfx.Aro(mx, q + 31, 12, P.texto, 1.6)
            else if (this.sobre == id)
                Gfx.Aro(mx, q + 31, 12, P.texto3, 1.2)
            this.Hit(id, px, q + 17, 28, 28, ObjBindMethod(this, "PonAc", n)), px += 28
        }
        q := F("Tamaño de la interfaz", "Agranda o achica textos y botones")
        this.Combo("azoo", cx, q + 13, 200, 36, ["90 %", "100 %", "110 %", "125 %"], this.Ind(this.zooms, this.escala), ObjBindMethod(this, "PonZoom"))
        q := F("Texto", "Nítido usa el ClearType de Windows cuando el fondo es liso")
        this.Combo("alet", cx, q + 13, 200, 36, ["Nítido", "Suave"], Gfx.letra = "Suave" ? 2 : 1, ObjBindMethod(this, "PonLetra"))
        q := F("Animaciones", "Al minimizar, maximizar y pasar el mouse")
        this.Llave("aani", xi + wi - 58, q + 20, this.animV, () => this.AlternaAnim())
        S("Números")
        q := F("Separador decimal", Motor.coma ? "1.250 se lee como mil doscientos cincuenta" : "1,250 se lee como mil doscientos cincuenta")
        this.Combo("asep", cx, q + 13, 200, 36, this.seps, Motor.coma ? 1 : 2, ObjBindMethod(this, "PonSep"))
        q := F("Decimales del resultado", "Automático muestra hasta 15 cifras")
        this.Combo("adec", cx, q + 13, 200, 36, this.decs, Motor.dec = "Auto" ? 1 : this.Ind(this.decs, String(Motor.dec)), ObjBindMethod(this, "PonDec"))
        q := F("Separar los miles", "Muestra 1" (Motor.coma ? "." : ",") "000" (Motor.coma ? "." : ",") "000 en lugar de 1000000")
        this.Llave("amil", xi + wi - 58, q + 20, Motor.miles, () => (Motor.miles := !Motor.miles, this.ver++))
        q := F("Copiar al calcular", "Cada resultado va directo al portapapeles")
        this.Llave("acop", xi + wi - 58, q + 20, this.autoCopia, () => this.autoCopia := !this.autoCopia)
        q := F("Actualizar monedas al entrar", "Trae las cotizaciones de internet al abrir la sección")
        this.Llave("amon", xi + wi - 58, q + 20, Moneda.sola, () => Moneda.sola := !Moneda.sola)
        S("Ventana e historial")
        L := [], n := 0
        for z in this.vistas {
            L.Push(z[2])
            if (z[1] = this.abrir)
                n := A_Index
        }
        L.Push("La última que usé"), n := n ? n : L.Length
        q := F("Al abrir, mostrar", "La sección con la que arranca la calculadora")
        this.Combo("aabr", cx, q + 13, 200, 36, L, n, ObjBindMethod(this, "PonAbrir"))
        q := F("Atajo global Ctrl+Alt+C", "Muestra u oculta la calculadora desde cualquier programa")
        this.Llave("aata", xi + wi - 58, q + 20, this.atajo, () => (this.atajo := !this.atajo, this.PonAtajo()))
        q := F("Iniciar con Windows", "La abre al encender la computadora")
        this.Llave("aini", xi + wi - 58, q + 20, this.inicioW, ObjBindMethod(this, "PonInicio"))
        q := F("Siempre visible", "Deja la calculadora encima de las demás ventanas (Ctrl+T)")
        this.Llave("asie", xi + wi - 58, q + 20, this.fijada, ObjBindMethod(this, "Siempre"))
        q := F("Recordar el historial", "Lo conserva al cerrar la calculadora")
        this.Llave("ahis", xi + wi - 58, q + 20, this.guardaH, () => this.guardaH := !this.guardaH)
        S("Atajos de teclado")
        A := [["Enter", "Calcular (otra vez repite la operación)"], ["Esc", "Borrar todo"], ["F9", "Cambiar el signo"], ["Ctrl+C · Ctrl+V", "Copiar el resultado y pegar"], ["Ctrl+Z", "Deshacer"], ["Ctrl+H", "Mostrar u ocultar el historial"], ["Ctrl+1 … Ctrl+9", "Cambiar de modo"], ["Tab", "Pasar al campo siguiente"], ["Clic derecho", "Copiar una fila del historial o de una base"]]
        Gfx.Caja(xi, yy, wi, A.Length * 28 + 16, 7, P.fun), Gfx.Borde(xi, yy, wi, A.Length * 28 + 16, 7, P.borde)
        for z in A
            Gfx.Texto(z[1], xi + 16, yy + 8 + (A_Index - 1) * 28, 150, 28, 13, P.texto, 0, "s"), Gfx.Texto(z[2], xi + 170, yy + 8 + (A_Index - 1) * 28, wi - 180, 28, 13, P.texto2, 0, "n", true)
        yy += A.Length * 28 + 16
        this.CierraZona("ajus", yy + 20)
    }
    static Llave(id, x, y, on, fn) {
        P := Tema.P
        this.Fondo(id, x, y, 42, 22, 11, on ? P.acento : P.campo)
        if !on
            Gfx.Borde(x, y, 42, 22, 11, P.texto3)
        Gfx.Punto(x + (on ? 31 : 11), y + 11, on ? 7 : 6, on ? P.enAcento : P.texto2)
        this.Hit(id, x - 4, y - 6, 50, 34, fn)
    }
    static Desliza(id, x, y, w, v, fn) {                    ; control deslizante de 0 a 1
        P := Tema.P, v := Max(0, Min(1, v)), px := x + 7 + (w - 14) * v, enc := this.sobre == id || this.presion == id
        Gfx.Caja(x + 4, y - 2, w - 8, 4, 2, P.texto3 & 0xFFFFFF | 0x60000000), Gfx.Caja(x + 4, y - 2, Max(4, px - x - 4), 4, 2, P.acento)
        Gfx.Punto(px, y, 7.5, P.tarjeta), Gfx.Aro(px, y, 7.5, P.borde, 1), Gfx.Punto(px, y, enc ? 5.4 : 4.4, P.acento)
        this.Hit(id, x - 4, y - 14, w + 8, 28, 0, ObjBindMethod(this, "DeslizaBaja", x, w, fn))
    }
    static DeslizaBaja(x, w, fn, mx, my, doble) {
        mv := (ax, ay) => fn.Call(Max(0, Min(1, (ax - x - 7) / (w - 14))))
        mv.Call(mx, my), this.arrastre := mv
    }
    static VidrioFn(k) => (v) => this.PonVidrio(k, Round(v * 100))
    static PonVidrio(k, v := "") {                          ; v vacío: da vuelta una llave
        if (k = "vidrioWin") {                              ; cambia el motor: se vuelve a aplicar el material
            Tema.vidrioWin := v, this.AplicaTema(), SetTimer(ObjBindMethod(this, "Guarda"), -700)
            return
        }
        if (k = "todo") {                                   ; vuelve a los valores de fábrica
            for cl, d in Tema.vidrioD
                Tema.%cl% := d
            Tema.Arma(), Papel.reg := "", this.Refresca()
        } else if (v = "") {
            Tema.%k% := !Tema.%k%
            if (k = "vivo")
                this.AplicaTema()                           ; cambia si la ventana sale o no en las capturas
            else
                Papel.reg := "", this.Refresca()
        } else if (Tema.%k% != v) {
            Tema.%k% := v, Papel.reg := ""
            if (k = "capa" || k = "tinte" && Tema.UsaWindows())     ; cambian los colores de los fondos
                Tema.Arma()
            this.Refresca()
        }
        SetTimer(ObjBindMethod(this, "Guarda"), -700)
    }
    static PonTema(k, L, i) {
        Tema.%k% := L[i], this.AplicaTema()
    }
    static PonMotor(i) {
        Tema.motor := this.motores[i], Tema.falla := false, Papel.clave := "", this.AplicaTema()
    }
    static PonLetra(i) {
        Gfx.letra := i = 2 ? "Suave" : "Nítido", this.Refresca()
    }
    static PonZoom(i) {
        this.escala := this.zooms[i], Gfx.esc := this.dpi / 96 * this.escala / 100, this.Refresca()
        if DllCall("IsZoomed", "ptr", this.hwnd)            ; maximizada: conserva su tamaño
            return
        r := Buffer(16), DllCall("GetWindowRect", "ptr", this.hwnd, "ptr", r), mi := Buffer(40, 0), NumPut("uint", 40, mi)
        DllCall("GetMonitorInfoW", "ptr", DllCall("MonitorFromWindow", "ptr", this.hwnd, "uint", 2, "ptr"), "ptr", mi)
        a := []
        loop 4
            a.Push(NumGet(mi, 16 + A_Index * 4, "int"))
        x := NumGet(r, 0, "int"), y := NumGet(r, 4, "int"), an := NumGet(r, 8, "int") - x, al := NumGet(r, 12, "int") - y
        w := Max(an, Min(a[3] - a[1], Round(700 * Gfx.esc))), h := Max(al, Min(a[4] - a[2], Round(600 * Gfx.esc)))
        if (w != an || h != al)                             ; solo crece si quedó más chica que el mínimo
            DllCall("SetWindowPos", "ptr", this.hwnd, "ptr", 0, "int", Max(a[1], Min(x, a[3] - w)), "int", Max(a[2], Min(y, a[4] - h)), "int", w, "int", h, "uint", 0x14)
    }
    static PonAbrir(i) => this.abrir := i > this.vistas.Length ? "ultima" : this.vistas[i][1]
    static PonAtajo() {
        try Hotkey("^!c", ObjBindMethod(this, "Alterna"), this.atajo ? "On" : "Off")
        catch {
            if this.atajo
                this.atajo := false, this.HasOwnProp("fAviso") ? this.Aviso("Ese atajo ya está en uso") : 0
        }
    }
    static Alterna(*) {
        if WinActive(this.hwnd)
            this.Estado(6)
        else {
            if DllCall("IsIconic", "ptr", this.hwnd)
                this.Estado(9)
            WinActivate(this.hwnd)
        }
    }
    static PonInicio() {
        r := "HKCU\Software\Microsoft\Windows\CurrentVersion\Run"
        try {
            if this.inicioW
                RegDelete(r, "CalculadoraFluent")
            else
                RegWrite(A_IsCompiled ? '"' A_ScriptFullPath '"' : '"' A_AhkPath '" "' A_ScriptFullPath '"', "REG_SZ", r, "CalculadoraFluent")
            this.inicioW := !this.inicioW
        } catch
            this.Aviso("Windows no permitió el cambio")
    }
    static PonAc(n) {
        Tema.acento := n, this.AplicaTema()
    }
    static PonDec(i) {
        Motor.dec := i = 1 ? "Auto" : Integer(this.decs[i]), this.ver++
    }
    static PonSep(i) {
        if (Motor.coma = (i = 1))
            return
        Motor.coma := i = 1, this.ver++
        a := Motor.coma ? "." : ",", b := Motor.coma ? "," : "."
        this.ed.t := StrReplace(this.ed.t, a, b), Motor.ansTxt := StrReplace(Motor.ansTxt, a, b), this.previa := StrReplace(this.previa, a, b)
        for q in this.hist
            q.e := StrReplace(q.e, a, b)
    }
}

;;IDIOMA-INICIO
; ══════════════════════════ IDIOMA DE LA INTERFAZ ════════════════════════
; Los textos se escriben en español en todo el programa y se traducen al dibujarlos.
; Lo que escribe la persona (documentos, nombres de archivo, búsquedas) nunca pasa por acá.
class Lengua {
    static lang := "es", en := Map(), pat := [], falta := 0
    static nombres := ["Español", "English"], codigos := ["es", "en"]
    static Sistema() {                                      ; español si Windows está en español; si no, inglés
        id := 0
        try id := DllCall("GetUserDefaultUILanguage", "ushort")
        return (id & 0x3FF) = 0x0A ? "es" : "en"
    }
    static Pon(c) {
        this.lang := c = "en" ? "en" : "es", this.ya.Clear()
        if (this.lang = "en" && !this.en.Count)            ; la lista se carga recién cuando hace falta
            LenguaEn.Carga()
    }
    static ya := Map()                                      ; lo que ya se tradujo con un patrón, o que no tiene traducción
    static Tr(s) {
        if (this.lang = "es" || !(s is String) || s = "")
            return s
        if this.en.Has(s)
            return this.en[s]
        if this.ya.Has(s)
            return this.ya[s]
        r := s
        if RegExMatch(s, "[A-Za-zÁÉÍÓÚáéíóúñÑ]")             ; los números solos no se traducen
            for p in this.pat                               ; textos armados con datos: «Lín 3, Col 5», «¿Reemplazar «nota.txt»?»
                if RegExMatch(s, p[1], &m) {
                    r := p[2] is String ? RegExReplace(s, p[1], p[2]) : p[2](m)
                    break
                }
        if (r == s && this.falta && RegExMatch(s, "[a-zA-ZáéíóúñÁÉÍÓÚÑ]{3}"))   ; solo para las pruebas: anota lo que falta traducir
            this.falta[s] := 1
        if (this.ya.Count > 3000)
            this.ya.Clear()
        return this.ya[s] := r
    }
    static Lineas(s) {                                      ; un texto de varios renglones: cada uno por separado
        if (this.lang = "es" || !InStr(s, "`n"))
            return this.Tr(s)
        r := ""
        loop parse s, "`n"
            r .= (A_Index = 1 ? "" : "`n") this.Tr(A_LoopField)
        return r
    }
}
Tr(s) => Lengua.Tr(s)

; ══════════════════════════ TRADUCCIONES AL INGLÉS ════════════════════════
; Se genera con act/hace_en.py a partir de act/en_comun.py y en.py: no editar a mano.
class LenguaEn {
    static Carga() {
        m := Lengua.en, p := Lengua.pat
        m["Sistema"] := "System"
        m["Oscuro"] := "Dark"
        m["Claro"] := "Light"
        m["Acrílico"] := "Acrylic"
        m["Sólido"] := "Solid"
        m["Predeterminado"] := "Default"
        m["Grafito"] := "Graphite"
        m["Más transparente"] := "More transparent"
        m["Más opaco"] := "More opaque"
        m["Nítido"] := "Sharp"
        m["Suave"] := "Smooth"
        m["Automático"] := "Automatic"
        m["Fondo de pantalla"] := "Wallpaper"
        m["Celeste"] := "Sky blue"
        m["Menta"] := "Mint"
        m["Violeta"] := "Violet"
        m["Rosa"] := "Pink"
        m["Naranja"] := "Orange"
        m["Rojo"] := "Red"
        m["Amarillo"] := "Yellow"
        m["Sistema (el de Windows)"] := "System (the Windows one)"
        m["Ajustes"] := "Settings"
        m["Actualizaciones"] := "Updates"
        m["Apariencia"] := "Appearance"
        m["Idioma"] := "Language"
        m["Idioma de los menús y botones"] := "Language of menus and buttons"
        m["Buscar actualizaciones automáticamente"] := "Check for updates automatically"
        m["Material de la ventana"] := "Window material"
        m["Tono liso, sin transparencia"] := "Plain color, no transparency"
        m["Tono liso: tu Windows no está mostrando la transparencia"] := "Plain color: your Windows is not showing transparency"
        m["Dibujado por el programa con tu fondo de pantalla"] := "Drawn by the app using your wallpaper"
        m["Dibujado por Windows"] := "Drawn by Windows"
        m["Color de fondo"] := "Background color"
        m["El de cada material, o el gris azulado del tema graphite de rustyfiles"] := "Each material's own, or the bluish gray of rustyfiles' graphite theme"
        m["Se nota en el tema oscuro y con el fondo liso"] := "Noticeable in the dark theme with a plain background"
        m["Transparencia"] := "Transparency"
        m["Con este material no cambia nada: el fondo es liso"] := "With this material it changes nothing: the background is plain"
        m["Cuánto se ve lo que hay detrás"] := "How much of what is behind shows through"
        m["Tema"] := "Theme"
        m["Oscuro, claro o el que use Windows"] := "Dark, light or whatever Windows uses"
        m["Color de acento"] := "Accent color"
        m["Tamaño de la interfaz"] := "Interface size"
        m["Agranda o achica menús y botones"] := "Makes menus and buttons bigger or smaller"
        m["Letra de los menús"] := "Menu font"
        m["Nítido usa el ClearType de Windows cuando el fondo es liso"] := "Sharp uses Windows ClearType when the background is plain"
        m["Animaciones"] := "Animations"
        m["Al minimizar, maximizar y pasar el mouse"] := "When minimizing, maximizing and hovering"
        m["Hecho por EsqueletonBX con AutoHotkey 2.0.35. No necesitás instalar AutoHotkey para usarlo."] := "Made by EsqueletonBX with AutoHotkey 2.0.35. You don't need to install AutoHotkey to use it."
        m["Abrir Configuración"] := "Open Settings"
        m["No se pudo abrir Configuración"] := "Couldn't open Settings"
        m["Te lleva a Configuración. Windows pide que lo elijas vos"] := "Takes you to Windows Settings. Windows asks you to choose it yourself"
        m["Siempre visible"] := "Always on top"
        m["Siempre visible: activado"] := "Always on top: on"
        m["Siempre visible: desactivado"] := "Always on top: off"
        m["Aceptar"] := "OK"
        m["Cancelar"] := "Cancel"
        m["Cerrar"] := "Close"
        m["Guardar"] := "Save"
        m["Minimizar"] := "Minimize"
        m["Maximizar"] := "Maximize"
        m["Restaurar"] := "Restore"
        m["Primero respondé la pregunta que está abierta"] := "First answer the open question"
        m["Cada vez que lo abro"] := "Every time I open it"
        m["Cada hora"] := "Every hour"
        m["Una vez por día"] := "Once a day"
        m["Una vez por semana"] := "Once a week"
        m["Nunca"] := "Never"
        m["Está apagado: podés buscarlas con el botón de arriba"] := "It's off: you can check with the button above"
        m["Sin enviar datos tuyos. Solo avisa: vos elegís cuándo instalar"] := "Sends none of your data. It only lets you know: you choose when to install"
        m["No se pudo conectar. Revisá internet"] := "Couldn't connect. Check your internet"
        m["GitHub no trajo los datos esperados"] := "GitHub didn't return the expected data"
        m["Tardó demasiado. Probá de nuevo más tarde"] := "It took too long. Try again later"
        m["Todavía no hay versiones publicadas"] := "No versions published yet"
        m["No se pudo descargar. Revisá internet"] := "Couldn't download. Check your internet"
        m["La descarga llegó incompleta. Probá de nuevo más tarde"] := "The download was incomplete. Try again later"
        m["Windows no dejó abrir el instalador"] := "Windows didn't allow opening the installer"
        m["Tenés la última versión"] := "You have the latest version"
        m["Tarda unos segundos y se vuelve a abrir sola"] := "It takes a few seconds and reopens by itself"
        m["Cuando termine, se cierra y se vuelve a abrir ya actualizado"] := "When it's done, it closes and reopens already updated"
        m["Todavía no se buscaron actualizaciones"] := "Updates haven't been checked yet"
        m["Descargando…"] := "Downloading…"
        m["Actualizar"] := "Update"
        m["Buscando…"] := "Checking…"
        m["Actualizar ahora"] := "Update now"
        m["Buscar actualizaciones"] := "Check for updates"
        m["Vidrio en vivo: se ve lo que hay detrás de la ventana"] := "Live glass: shows what is behind the window"
        m["Ver lo que hay detrás"] := "Show what is behind"
        m["Tu Windows no lo permite: se ve el fondo de pantalla"] := "Your Windows doesn't allow it: the wallpaper is shown"
        m["En vivo: íconos y ventanas de atrás"] := "Live: icons and windows behind"
        m["Solo el fondo de pantalla. La ventana sale en las capturas"] := "Only the wallpaper. The window appears in screenshots"
        m["Escarcha"] := "Frost"
        m["Cuánto se desenfoca lo que hay detrás"] := "How much what is behind is blurred"
        m["Tinte"] := "Tint"
        m["Oscurece o aclara el vidrio para que se lea bien"] := "Darkens or lightens the glass so text is easy to read"
        m["Refracción de bordes"] := "Edge refraction"
        m["Los bordes curvan lo de atrás, como un vidrio grueso"] := "The edges bend what is behind, like thick glass"
        m["Saturación de color"] := "Color saturation"
        m["Colores más apagados o más vivos"] := "Duller or more vivid colors"
        m["Capa de superficie"] := "Surface layer"
        m["Un velo claro y parejo por encima del vidrio"] := "An even, light veil over the glass"
        m["Sin refracción si está maximizada"] := "No refraction when maximized"
        m["Desactiva la refracción de bordes en las ventanas maximizadas"] := "Turns off edge refraction on maximized windows"
        m["Congelar el vidrio cuando no esté al frente"] := "Freeze the glass when not in front"
        m["Se actualiza solo mientras la ventana está adelante. Gasta menos"] := "Updates only while the window is in front. Uses less power"
        m["Configuración de HyperGlass"] := "HyperGlass settings"
        m["Los cambios se ven al instante"] := "Changes show instantly"
        m["Restablecer valores"] := "Reset to defaults"
        m["Cuánto se desenfoca. En 0 es transparente"] := "How much it blurs. At 0 it is clear"
        m["Cuánto tono del tema va encima del vidrio"] := "How much theme tone goes over the glass"
        m["Cuánto desvían los bordes lo de atrás"] := "How much the edges bend what is behind"
        m["Qué tan intensos se ven los colores"] := "How intense the colors look"
        m["Cuánto cubren el vidrio los fondos. Muy baja, cuesta leer"] := "How much the surfaces cover the glass. Too low is hard to read"
        m["Guarda la última imagen y gasta menos"] := "Keeps the last image and uses less power"
        m["Actualizar el vidrio al arrastrar"] := "Update the glass while dragging"
        m["Copia lo de atrás en cada movimiento. Puede quedar atrasado"] := "Copies what is behind on every move. It may lag behind"
        m["Mientras arrastrás, el fondo queda quieto y se actualiza al soltar"] := "While dragging, the background stays still and updates on release"
        m["Motor del vidrio"] := "Glass engine"
        m["Propio"] := "Own"
        m["Windows: fluido al arrastrar, con menos ajustes"] := "Windows: smooth when dragging, fewer settings"
        m["Windows no muestra transparencias: se usa el propio"] := "Windows isn't showing transparency: the app's own glass is used"
        m["Propio: todos los ajustes, quieto al arrastrar"] := "Own: all settings, still while dragging"
        m["Los efectos de transparencia de Windows están apagados: se usa el propio"] := "Windows transparency effects are off: the app's own glass is used"
        m["El origen del efecto no está en Automático: se usa el propio"] := "The effect source isn't Automatic: the app's own glass is used"
        m["Gris acrílico liso, igual que en rustyfiles"] := "Plain acrylic gray, same as rustyfiles"
        m["Número mal escrito"] := "Badly written number"
        m["Expresión vacía"] := "Empty expression"
        m["Sobra un paréntesis"] := "Extra parenthesis"
        m["Expresión incompleta"] := "Incomplete expression"
        m["Faltan datos: usá a`;b"] := "Missing data: use a`;b"
        m["Cantidad de datos incorrecta"] := "Wrong number of values"
        m["Falta cerrar un paréntesis"] := "A parenthesis is not closed"
        m["Número demasiado grande"] := "Number too large"
        m["La x se usa en Gráficas y Ecuaciones"] := "x is used in Graphing and Equations"
        m["No se puede dividir por cero"] := "Can't divide by zero"
        m["Se necesita n ≥ r ≥ 0"] := "n ≥ r ≥ 0 is needed"
        m["Raíz de un número negativo"] := "Root of a negative number"
        m["Se necesita un número entero"] := "A whole number is needed"
        m["Factorial de un número negativo"] := "Factorial of a negative number"
        m["Gamma no está definida ahí"] := "Gamma is not defined there"
        m["La tangente no está definida ahí"] := "Tangent is not defined there"
        m["Logaritmo de un número no positivo"] := "Logarithm of a non-positive number"
        m["El valor debe estar entre -1 y 1"] := "The value must be between -1 and 1"
        m["El valor debe ser 1 o mayor"] := "The value must be 1 or more"
        m["Base de logaritmo no válida"] := "Invalid logarithm base"
        m["Índice de raíz no válido"] := "Invalid root index"
        m["Completá los campos"] := "Fill in the fields"
        m["Escribí una lista de números separados por espacio o `;"] := "Type a list of numbers separated by spaces or `;"
        m["No entra en 64 bits"] := "It doesn't fit in 64 bits"
        m["Desplazamiento negativo"] := "Negative shift"
        m["No se puede calcular"] := "Can't calculate"
        m["No se puede calcular con esos datos"] := "Can't calculate with that data"
        m["El texto es demasiado largo"] := "The text is too long"
        m["Longitud"] := "Length"
        m["Masa"] := "Mass"
        m["Temperatura"] := "Temperature"
        m["Superficie"] := "Area"
        m["Volumen"] := "Volume"
        m["Velocidad"] := "Speed"
        m["Tiempo"] := "Time"
        m["Datos"] := "Data"
        m["Energía"] := "Energy"
        m["Potencia"] := "Power"
        m["Presión"] := "Pressure"
        m["Ángulo"] := "Angle"
        m["Consumo"] := "Fuel economy"
        m["Fuerza"] := "Force"
        m["Caudal"] := "Flow rate"
        m["Densidad"] := "Density"
        m["Frecuencia"] := "Frequency"
        m["Milímetro"] := "Millimeter"
        m["Centímetro"] := "Centimeter"
        m["Metro"] := "Meter"
        m["Kilómetro"] := "Kilometer"
        m["Pulgada"] := "Inch"
        m["Pie"] := "Foot"
        m["Yarda"] := "Yard"
        m["Milla"] := "Mile"
        m["Milla náutica"] := "Nautical mile"
        m["Micrómetro"] := "Micrometer"
        m["Nanómetro"] := "Nanometer"
        m["Año luz"] := "Light-year"
        m["Miligramo"] := "Milligram"
        m["Gramo"] := "Gram"
        m["Kilogramo"] := "Kilogram"
        m["Tonelada"] := "Tonne"
        m["Onza"] := "Ounce"
        m["Libra"] := "Pound"
        m["Quintal métrico"] := "Metric quintal"
        m["Quilate"] := "Carat"
        m["Centímetro²"] := "Square centimeter"
        m["Metro²"] := "Square meter"
        m["Hectárea"] := "Hectare"
        m["Kilómetro²"] := "Square kilometer"
        m["Pulgada²"] := "Square inch"
        m["Pie²"] := "Square foot"
        m["Milla²"] := "Square mile"
        m["Mililitro"] := "Milliliter"
        m["Litro"] := "Liter"
        m["Metro cúbico"] := "Cubic meter"
        m["Centímetro cúbico"] := "Cubic centimeter"
        m["Cucharadita"] := "Teaspoon"
        m["Cucharada"] := "Tablespoon"
        m["Taza (EE. UU.)"] := "Cup (US)"
        m["Onza líquida"] := "Fluid ounce"
        m["Pinta (EE. UU.)"] := "Pint (US)"
        m["Galón (EE. UU.)"] := "Gallon (US)"
        m["Pie cúbico"] := "Cubic foot"
        m["Metro/segundo"] := "Meter/second"
        m["Kilómetro/hora"] := "Kilometer/hour"
        m["Milla/hora"] := "Mile/hour"
        m["Nudo"] := "Knot"
        m["Pie/segundo"] := "Foot/second"
        m["Milisegundo"] := "Millisecond"
        m["Segundo"] := "Second"
        m["Minuto"] := "Minute"
        m["Hora"] := "Hour"
        m["Día"] := "Day"
        m["Semana"] := "Week"
        m["Mes (30,44 días)"] := "Month (30.44 days)"
        m["Año (365,24 días)"] := "Year (365.24 days)"
        m["Caloría"] := "Calorie"
        m["Kilocaloría"] := "Kilocalorie"
        m["Watt-hora"] := "Watt-hour"
        m["Kilowatt-hora"] := "Kilowatt-hour"
        m["Electronvoltio"] := "Electronvolt"
        m["Caballo de vapor"] := "Metric horsepower"
        m["Frigoría/hora"] := "Frigorie/hour"
        m["Atmósfera"] := "Atmosphere"
        m["mm de mercurio"] := "mm of mercury"
        m["Grado"] := "Degree"
        m["Radián"] := "Radian"
        m["Gradián"] := "Gradian"
        m["Minuto de arco"] := "Arcminute"
        m["Segundo de arco"] := "Arcsecond"
        m["Vuelta"] := "Turn"
        m["Litros/100 km"] := "Liters/100 km"
        m["Kilómetros/litro"] := "Kilometers/liter"
        m["Millas/galón (EE. UU.)"] := "Miles/gallon (US)"
        m["Kilogramo-fuerza"] := "Kilogram-force"
        m["Libra-fuerza"] := "Pound-force"
        m["Dina"] := "Dyne"
        m["Newton metro"] := "Newton meter"
        m["Kilogramo-fuerza metro"] := "Kilogram-force meter"
        m["Libra-pie"] := "Pound-foot"
        m["Libra-pulgada"] := "Pound-inch"
        m["Litro/segundo"] := "Liter/second"
        m["Litro/minuto"] := "Liter/minute"
        m["Litro/hora"] := "Liter/hour"
        m["Metro cúbico/hora"] := "Cubic meter/hour"
        m["Galón/minuto (EE. UU.)"] := "Gallon/minute (US)"
        m["Kilogramo/metro cúbico"] := "Kilogram/cubic meter"
        m["Gramo/centímetro cúbico"] := "Gram/cubic centimeter"
        m["Gramo/litro"] := "Gram/liter"
        m["Libra/pie cúbico"] := "Pound/cubic foot"
        m["Vueltas/minuto"] := "Revolutions/minute"
        m["Por debajo del cero absoluto"] := "Below absolute zero"
        m["Ingresá un valor mayor que cero"] := "Enter a value greater than zero"
        m["En todas las unidades"] := "In all units"
        m["Escribí un valor o una cuenta. Clic en un resultado para copiarlo."] := "Type a value or a calculation. Click a result to copy it."
        m["Peso argentino"] := "Argentine peso"
        m["Dólar (referencia)"] := "Dollar (reference)"
        m["Dólar oficial"] := "Official dollar"
        m["Dólar blue"] := "Blue dollar"
        m["Dólar MEP"] := "MEP dollar"
        m["Dólar CCL"] := "CCL dollar"
        m["Dólar tarjeta"] := "Card dollar"
        m["Dólar cripto"] := "Crypto dollar"
        m["Real"] := "Brazilian real"
        m["Peso uruguayo"] := "Uruguayan peso"
        m["Peso chileno"] := "Chilean peso"
        m["Guaraní"] := "Guarani"
        m["Sol peruano"] := "Peruvian sol"
        m["Peso colombiano"] := "Colombian peso"
        m["Peso mexicano"] := "Mexican peso"
        m["Libra esterlina"] := "Pound sterling"
        m["Franco suizo"] := "Swiss franc"
        m["Dólar canadiense"] := "Canadian dollar"
        m["Dólar australiano"] := "Australian dollar"
        m["Consultando…"] := "Fetching…"
        m["No se pudo conectar. Revisá internet y tocá «Actualizar»"] := "Couldn't connect. Check your internet and click “Update”"
        m["No hay cotización para esa moneda"] := "There is no rate for that currency"
        m["Tocá «Actualizar» para traer las cotizaciones de internet"] := "Click “Update” to get the rates from the internet"
        m["Todavía no hay cotizaciones"] := "No rates yet"
        m["El dólar hoy, en pesos"] := "The dollar today, in pesos"
        m["Todavía no llegaron. Tocá «Actualizar» para intentarlo de nuevo."] := "They haven't arrived yet. Click “Update” to try again."
        m["Los dólares que tenés se toman a precio de compra y los que querés comprar, a precio de venta. Valores orientativos."] := "Dollars you have are taken at the buy price and the ones you want to buy at the sell price. Approximate values."
        m["Cuadrática"] := "Quadratic"
        m["Lineal"] := "Linear"
        m["Cúbica"] := "Cubic"
        m["Sistema 2×2"] := "2×2 system"
        m["Sistema 3×3"] := "3×3 system"
        m["Cada fila: coeficientes de x, y, z y el término independiente"] := "Each row: coefficients of x, y, z and the constant term"
        m["Ecuación 1"] := "Equation 1"
        m["Ecuación 2"] := "Equation 2"
        m["Ecuación 3"] := "Equation 3"
        m["Cualquier f(x)"] := "Any f(x)"
        m["Busca los valores de x donde f(x) = 0 (ángulos en radianes)"] := "Finds the values of x where f(x) = 0 (angles in radians)"
        m["Desde"] := "From"
        m["Hasta"] := "To"
        m["Derivada e integral"] := "Derivative and integral"
        m["Derivada en un punto y área entre «Desde» y «Hasta» (en radianes)"] := "Derivative at a point and area between “From” and “To” (in radians)"
        m["Derivar en x ="] := "Derive at x ="
        m["Tabla de valores"] := "Table of values"
        m["Los valores de f(x) entre dos puntos (en radianes)"] := "The values of f(x) between two points (in radians)"
        m["Paso"] := "Step"
        m["Resultado"] := "Result"
        m["Infinitas soluciones"] := "Infinitely many solutions"
        m["Sin solución"] := "No solution"
        m["Con a = 0 no es cuadrática"] := "With a = 0 it isn't quadratic"
        m["Raíces complejas"] := "Complex roots"
        m["Raíz doble"] := "Double root"
        m["Dos raíces reales"] := "Two real roots"
        m["Discriminante"] := "Discriminant"
        m["Vértice"] := "Vertex"
        m["Con a = 0 no es cúbica"] := "With a = 0 it isn't cubic"
        m["Una real y dos complejas"] := "One real and two complex"
        m["Raíz triple"] := "Triple root"
        m["Raíces reales, una repetida"] := "Real roots, one repeated"
        m["Tres raíces reales"] := "Three real roots"
        m["Determinante"] := "Determinant"
        m["«Desde» debe ser menor que «Hasta»"] := "“From” must be less than “To”"
        m["No encontré raíces en el intervalo"] := "I didn't find roots in the interval"
        m["Nota"] := "Note"
        m["Si la curva solo toca el eje, probá verla en Gráficas"] := "If the curve only touches the axis, try viewing it in Graphing"
        m["Derivar en x"] := "Derive at x"
        m["Derivada"] := "Derivative"
        m["No está definida en ese punto"] := "It isn't defined at that point"
        m["La función no está definida en todo el intervalo"] := "The function isn't defined on the whole interval"
        m["Son demasiados valores: usá un paso más grande"] := "Too many values: use a bigger step"
        m["No definida"] := "Undefined"
        m["Círculo"] := "Circle"
        m["Con el radio salen todas las demás medidas"] := "From the radius come all the other measures"
        m["Radio"] := "Radius"
        m["Rectángulo"] := "Rectangle"
        m["Área, perímetro y diagonal"] := "Area, perimeter and diagonal"
        m["Altura"] := "Height"
        m["Triángulo"] := "Triangle"
        m["A partir de los tres lados"] := "From the three sides"
        m["Lado a"] := "Side a"
        m["Lado b"] := "Side b"
        m["Lado c"] := "Side c"
        m["Pitágoras"] := "Pythagoras"
        m["Completá dos lados y dejá vacío el que querés calcular"] := "Fill in two sides and leave empty the one you want"
        m["Cateto a"] := "Leg a"
        m["Cateto b"] := "Leg b"
        m["Hipotenusa"] := "Hypotenuse"
        m["Polígono regular"] := "Regular polygon"
        m["Todos los lados iguales"] := "All sides equal"
        m["Cantidad de lados"] := "Number of sides"
        m["Lado"] := "Side"
        m["Caja"] := "Box"
        m["Medidas en centímetros para ver también los litros"] := "Measures in centimeters to also see the liters"
        m["Largo"] := "Length"
        m["Ancho"] := "Width"
        m["Alto"] := "Height"
        m["Cilindro, cono y esfera"] := "Cylinder, cone and sphere"
        m["La esfera usa solo el radio"] := "The sphere uses only the radius"
        m["Área"] := "Area"
        m["Perímetro"] := "Perimeter"
        m["Diámetro"] := "Diameter"
        m["Con esos lados no se puede formar un triángulo"] := "Those sides can't form a triangle"
        m["Ángulos A · B · C"] := "Angles A · B · C"
        m["Equilátero"] := "Equilateral"
        m["Isósceles"] := "Isosceles"
        m["Escaleno"] := "Scalene"
        m["rectángulo"] := "right"
        m["acutángulo"] := "acute"
        m["obtusángulo"] := "obtuse"
        m["Dejá vacío solo el lado que querés calcular"] := "Leave empty only the side you want to calculate"
        m["La hipotenusa debe ser el lado más largo"] := "The hypotenuse must be the longest side"
        m["Lados"] := "Sides"
        m["Apotema"] := "Apothem"
        m["Ángulo interior"] := "Interior angle"
        m["En litros (si son cm)"] := "In liters (if cm)"
        m["Volumen del cilindro"] := "Cylinder volume"
        m["Volumen del cono"] := "Cone volume"
        m["Volumen de la esfera"] := "Sphere volume"
        m["Superficie del cilindro"] := "Cylinder surface"
        m["Superficie del cono"] := "Cone surface"
        m["Superficie de la esfera"] := "Sphere surface"
        m["Ley de Ohm"] := "Ohm's law"
        m["Completá dos valores y dejá vacíos los otros dos"] := "Fill in two values and leave the other two empty"
        m["Tensión (V)"] := "Voltage (V)"
        m["Corriente (A)"] := "Current (A)"
        m["Resistencia (Ω)"] := "Resistance (Ω)"
        m["Potencia (W)"] := "Power (W)"
        m["Consumo eléctrico"] := "Power consumption"
        m["Cuánto gasta un aparato"] := "How much an appliance uses"
        m["Horas por día"] := "Hours per day"
        m["Días"] := "Days"
        m["Precio del kWh"] := "Price per kWh"
        m["Combustible"] := "Fuel"
        m["Costo de un viaje"] := "Cost of a trip"
        m["Distancia (km)"] := "Distance (km)"
        m["Consumo (l/100 km)"] := "Consumption (l/100 km)"
        m["Precio por litro"] := "Price per liter"
        m["Personas"] := "People"
        m["Movimiento"] := "Motion"
        m["Aceleración constante, en metros y segundos"] := "Constant acceleration, in meters and seconds"
        m["Velocidad inicial"] := "Initial speed"
        m["Aceleración"] := "Acceleration"
        m["Velocidad media"] := "Average speed"
        m["Tiempo como 1:30 (horas y minutos)"] := "Time as 1:30 (hours and minutes)"
        m["Tiempo (h:mm)"] := "Time (h:mm)"
        m["Tensión"] := "Voltage"
        m["Corriente"] := "Current"
        m["Resistencia"] := "Resistance"
        m["Completá exactamente dos valores"] := "Fill in exactly two values"
        m["Costo por día"] := "Cost per day"
        m["Distancia"] := "Distance"
        m["Costo del viaje"] := "Trip cost"
        m["Costo por km"] := "Cost per km"
        m["Por persona"] := "Per person"
        m["El tiempo no puede ser negativo"] := "Time can't be negative"
        m["Velocidad final"] := "Final speed"
        m["Desplazamiento"] := "Displacement"
        m["En km/h"] := "In km/h"
        m["Escribí el tiempo como 1:45"] := "Type the time as 1:45"
        m["Ritmo"] := "Pace"
        m["En m/s"] := "In m/s"
        m["Colores"] := "Colors"
        m["Escribí #60CDFF o 96, 205, 255"] := "Type #60CDFF or 96, 205, 255"
        m["Texto"] := "Text"
        m["Cuenta letras y palabras y lo pasa a otros códigos"] := "Counts letters and words and converts to other codes"
        m["Red IPv4"] := "IPv4 network"
        m["Dirección con máscara, como 192.168.1.10/24"] := "Address with mask, like 192.168.1.10/24"
        m["Dirección"] := "Address"
        m["Descarga"] := "Download"
        m["Cuánto tarda en bajar un archivo"] := "How long a file takes to download"
        m["Tamaño"] := "Size"
        m["Unidad"] := "Unit"
        m["Velocidad (Mbps)"] := "Speed (Mbps)"
        m["Fecha Unix"] := "Unix time"
        m["Un número de segundos, o una fecha como 31/12/2026 18:30"] := "A number of seconds, or a date like 31/12/2026 18:30"
        m["Valor"] := "Value"
        m["Escribí el color como #60CDFF o 96, 205, 255"] := "Type the color as #60CDFF or 96, 205, 255"
        m["Opuesto"] := "Opposite"
        m["Texto encima"] := "Text on top"
        m["Se lee mejor en negro"] := "Reads better in black"
        m["Se lee mejor en blanco"] := "Reads better in white"
        m["Escribí un texto"] := "Type some text"
        m["Letras y signos"] := "Letters and symbols"
        m["Palabras"] := "Words"
        m["Códigos"] := "Codes"
        m["Binario"] := "Binary"
        m["minúsculas"] := "lowercase"
        m["Al revés"] := "Reversed"
        m["Escribí la dirección como 192.168.1.10/24"] := "Type the address as 192.168.1.10/24"
        m["Equipos posibles"] := "Possible hosts"
        m["Primero · Último"] := "First · Last"
        m["Difusión (broadcast)"] := "Broadcast"
        m["Máscara"] := "Mask"
        m["Máscara inversa"] := "Wildcard mask"
        m["Este mismo equipo"] := "This same computer"
        m["Privada (red local)"] := "Private (local network)"
        m["Pública o especial"] := "Public or special"
        m["Velocidad real"] := "Real speed"
        m["Es el mínimo teórico: suele tardar un poco más"] := "This is the theoretical minimum: it usually takes a bit longer"
        m["Fecha fuera de rango"] := "Date out of range"
        m["Hora de tu zona"] := "Local time"
        m["Hora universal (UTC)"] := "Universal time (UTC)"
        m["Escribí un número o una fecha como 31/12/2026 18:30"] := "Type a number or a date like 31/12/2026 18:30"
        m["Segundos"] := "Seconds"
        m["Milisegundos"] := "Milliseconds"
        m["Operaciones"] := "Operations"
        m["Separá los números con espacio y las filas con punto y coma"] := "Separate numbers with spaces and rows with semicolons"
        m["Matriz A"] := "Matrix A"
        m["Matriz B"] := "Matrix B"
        m["Operación"] := "Operation"
        m["Una matriz"] := "One matrix"
        m["Determinante, rango, traza, transpuesta e inversa"] := "Determinant, rank, trace, transpose and inverse"
        m["Vectores"] := "Vectors"
        m["Dos vectores con la misma cantidad de componentes"] := "Two vectors with the same number of components"
        m["A y B deben tener el mismo tamaño"] := "A and B must be the same size"
        m["Las columnas de la primera deben coincidir con las filas de la segunda"] := "The first one's columns must match the second one's rows"
        m["Traza"] := "Trace"
        m["Rango"] := "Rank"
        m["Transpuesta"] := "Transpose"
        m["Inversa"] := "Inverse"
        m["No tiene (determinante 0)"] := "None (determinant 0)"
        m["u y v deben tener la misma cantidad de componentes"] := "u and v must have the same number of components"
        m["Producto escalar"] := "Dot product"
        m["Producto vectorial"] := "Cross product"
        m["Resumen de datos"] := "Data summary"
        m["Separá los números con espacio o punto y coma"] := "Separate numbers with spaces or semicolons"
        m["Regresión lineal"] := "Linear regression"
        m["Misma cantidad de valores en X y en Y"] := "Same number of values in X and Y"
        m["Valores X"] := "X values"
        m["Valores Y"] := "Y values"
        m["Distribución normal: probabilidad de un valor"] := "Normal distribution: probability of a value"
        m["Media"] := "Mean"
        m["Desvío"] := "Std. deviation"
        m["Valor x"] := "Value x"
        m["Probabilidad de k éxitos en n intentos"] := "Probability of k successes in n trials"
        m["Intentos n"] := "Trials n"
        m["Probabilidad (%)"] := "Probability (%)"
        m["Éxitos k"] := "Successes k"
        m["Hasta 5.000 datos"] := "Up to 5,000 values"
        m["Mediana"] := "Median"
        m["Moda"] := "Mode"
        m["No hay (todos distintos)"] := "None (all different)"
        m["Suma"] := "Sum"
        m["Cantidad"] := "Count"
        m["Mínimo · Máximo"] := "Minimum · Maximum"
        m["Cuartiles Q1 · Q3"] := "Quartiles Q1 · Q3"
        m["Desvío muestral"] := "Sample std. deviation"
        m["Varianza muestral"] := "Sample variance"
        m["Desvío poblacional"] := "Population std. deviation"
        m["Varianza poblacional"] := "Population variance"
        m["Coef. de variación"] := "Coef. of variation"
        m["Se necesitan al menos 2 puntos"] := "At least 2 points are needed"
        m["Todos los valores de X son iguales"] := "All X values are equal"
        m["Recta"] := "Line"
        m["Pendiente"] := "Slope"
        m["Ordenada al origen"] := "Intercept"
        m["Correlación r"] := "Correlation r"
        m["El desvío debe ser mayor que cero"] := "The deviation must be greater than zero"
        m["Puntaje z"] := "z-score"
        m["Intentos"] := "Trials"
        m["Éxitos"] := "Successes"
        m["Probabilidad"] := "Probability"
        m["La probabilidad va de 0 a 100"] := "Probability goes from 0 to 100"
        m["Valor esperado"] := "Expected value"
        m["Agrega o descuenta el IVA de un importe"] := "Adds or removes VAT from an amount"
        m["Importe"] := "Amount"
        m["Alícuota (%)"] := "Rate (%)"
        m["El importe es"] := "The amount is"
        m["Neto (sin IVA)"] := "Net (without VAT)"
        m["Final (con IVA)"] := "Final (with VAT)"
        m["Porcentajes"] := "Percentages"
        m["Todas las cuentas de porcentaje entre A y B"] := "Every percentage calculation between A and B"
        m["Descuento"] := "Discount"
        m["Podés encadenar descuentos: 20 + 10"] := "You can chain discounts: 20 + 10"
        m["Precio"] := "Price"
        m["Descuento (%)"] := "Discount (%)"
        m["Descuento extra (%)"] := "Extra discount (%)"
        m["Préstamo"] := "Loan"
        m["Sistema francés, cuota fija"] := "Fixed installment (French system)"
        m["Monto"] := "Amount"
        m["Tasa anual TNA (%)"] := "Annual rate (%)"
        m["Cuotas (meses)"] := "Installments (months)"
        m["Interés compuesto"] := "Compound interest"
        m["Con aporte mensual opcional"] := "With optional monthly deposit"
        m["Capital inicial"] := "Initial capital"
        m["Meses"] := "Months"
        m["Aporte mensual"] := "Monthly deposit"
        m["Margen"] := "Margin"
        m["Costo, precio de venta y ganancia"] := "Cost, selling price and profit"
        m["Costo"] := "Cost"
        m["Precio de venta"] := "Selling price"
        m["Dividir cuenta"] := "Split the bill"
        m["Propina y total por persona"] := "Tip and total per person"
        m["Propina (%)"] := "Tip (%)"
        m["Propina"] := "Tip"
        m["Plazo fijo"] := "Fixed-term deposit"
        m["Interés simple a una cantidad de días"] := "Simple interest over a number of days"
        m["Capital"] := "Principal"
        m["Plazo"] := "Term"
        m["Contado o cuotas"] := "Cash or installments"
        m["Compara pagar todo hoy con pagar en cuotas fijas, según la inflación"] := "Compares paying everything today with fixed installments, given inflation"
        m["Precio de contado"] := "Cash price"
        m["Valor de cada cuota"] := "Installment amount"
        m["Cantidad de cuotas"] := "Number of installments"
        m["Inflación mensual (%)"] := "Monthly inflation (%)"
        m["Cuotas"] := "Installments"
        m["Inflación"] := "Inflation"
        m["Cuánto vale un importe después de varios meses"] := "What an amount is worth after several months"
        m["Qué conviene"] := "Better deal"
        m["Compara el precio por unidad de dos productos"] := "Compares the unit price of two products"
        m["Precio A"] := "Price A"
        m["Cantidad A"] := "Quantity A"
        m["Precio B"] := "Price B"
        m["Cantidad B"] := "Quantity B"
        m["Aumento"] := "Raise"
        m["Cuánto cambió un sueldo o un precio"] := "How much a salary or a price changed"
        m["Antes"] := "Before"
        m["Después"] := "After"
        m["Inflación del período (%)"] := "Inflation in the period (%)"
        m["Alícuota"] := "Rate"
        m["Alícuota no válida"] := "Invalid rate"
        m["Final con IVA"] := "Final with VAT"
        m["Neto sin IVA"] := "Net without VAT"
        m["Precio final"] := "Final price"
        m["Ahorrás"] := "You save"
        m["Descuento total"] := "Total discount"
        m["Tasa"] := "Rate"
        m["La tasa no puede ser negativa"] := "The rate can't be negative"
        m["Cuota mensual"] := "Monthly installment"
        m["Total a pagar"] := "Total to pay"
        m["Intereses"] := "Interest"
        m["Tasa efectiva anual (TEA)"] := "Effective annual rate"
        m["Total final"] := "Final total"
        m["Ganancia"] := "Profit"
        m["Total aportado"] := "Total deposited"
        m["Margen sobre la venta"] := "Margin on sale"
        m["Recargo sobre el costo"] := "Markup on cost"
        m["Cada persona paga"] := "Each person pays"
        m["Total con propina"] := "Total with tip"
        m["Inflación no válida"] := "Invalid inflation"
        m["Da casi lo mismo"] := "It's almost the same"
        m["En cuotas"] := "In installments"
        m["De contado"] := "In cash"
        m["Las cuotas, en plata de hoy"] := "The installments, in today's money"
        m["Total que pagás en cuotas"] := "Total you pay in installments"
        m["Recargo sin contar inflación"] := "Surcharge without inflation"
        m["Supuesto"] := "Assumption"
        m["La primera cuota se paga dentro de un mes"] := "The first installment is paid in a month"
        m["Para comprar lo mismo vas a necesitar"] := "To buy the same you'll need"
        m["Ese importe va a valer, en plata de hoy"] := "That amount will be worth, in today's money"
        m["Inflación acumulada"] := "Accumulated inflation"
        m["Equivale por año a"] := "Equivalent per year to"
        m["Los dos igual"] := "Both the same"
        m["El A"] := "A"
        m["El B"] := "B"
        m["Es más barato en"] := "It is cheaper by"
        m["Precio por unidad A"] := "Unit price A"
        m["Precio por unidad B"] := "Unit price B"
        m["Cambio"] := "Change"
        m["Cambio real, contra la inflación"] := "Real change, against inflation"
        m["Para empatarle a la inflación"] := "To keep up with inflation"
        m["Cobrás al vencer"] := "You get at maturity"
        m["Interés"] := "Interest"
        m["Rendimiento del período"] := "Return for the period"
        m["Diferencia"] := "Difference"
        m["Fechas como día/mes/año"] := "Dates as day/month/year"
        m["Sumar o restar"] := "Add or subtract"
        m["Usá números negativos para restar"] := "Use negative numbers to subtract"
        m["Fecha"] := "Date"
        m["Años"] := "Years"
        m["Edad"] := "Age"
        m["Edad exacta y próximo cumpleaños"] := "Exact age and next birthday"
        m["Fecha de nacimiento"] := "Date of birth"
        m["Horas"] := "Hours"
        m["Suma de horas como 8:30 7:45 -1:15"] := "Add times like 8:30 7:45 -1:15"
        m["Completá la fecha"] := "Fill in the date"
        m["Escribí la fecha como 31/12/2026"] := "Type the date as 31/12/2026"
        m["Esa fecha no existe"] := "That date doesn't exist"
        m["Equivale a"] := "Equals"
        m["Semanas"] := "Weeks"
        m["Días hábiles"] := "Business days"
        m["Semana del año"] := "Week of the year"
        m["Día del año"] := "Day of the year"
        m["Esa fecha todavía no llegó"] := "That date hasn't come yet"
        m["Días vividos"] := "Days lived"
        m["Naciste un"] := "You were born on a"
        m["Próximo cumpleaños"] := "Next birthday"
        m["¡Es hoy!"] := "It's today!"
        m["Escribí las horas como 8:30"] := "Type the hours as 8:30"
        m["En horas decimales"] := "In decimal hours"
        m["Minutos"] := "Minutes"
        m["Promedio"] := "Average"
        m["lunes"] := "Monday"
        m["martes"] := "Tuesday"
        m["miércoles"] := "Wednesday"
        m["jueves"] := "Thursday"
        m["viernes"] := "Friday"
        m["sábado"] := "Saturday"
        m["domingo"] := "Sunday"
        m["Primos y divisores"] := "Primes and divisors"
        m["Para números enteros positivos"] := "For positive whole numbers"
        m["Número"] := "Number"
        m["Dos o más enteros separados por espacio"] := "Two or more whole numbers separated by spaces"
        m["Números"] := "Numbers"
        m["Fracciones"] := "Fractions"
        m["Convierte un decimal en fracción"] := "Converts a decimal into a fraction"
        m["Decimal o cuenta"] := "Decimal or calculation"
        m["Romanos"] := "Roman numerals"
        m["Funciona en los dos sentidos, de 1 a 3999"] := "Works both ways, from 1 to 3999"
        m["Romano"] := "Roman"
        m["En letras"] := "In words (Spanish)"
        m["Para cheques, recibos y contratos"] := "For checks, receipts and contracts (in Spanish)"
        m["Terminar en"] := "End with"
        m["Solo el número"] := "Just the number"
        m["Regla de tres"] := "Rule of three"
        m["Si A es a B, entonces C es a…"] := "If A is to B, then C is to…"
        m["Tipo"] := "Type"
        m["Directa"] := "Direct"
        m["Convierte un entero entre bases de 2 a 36"] := "Converts a whole number between bases 2 to 36"
        m["Base de origen"] := "From base"
        m["Base de destino"] := "To base"
        m["Combinatoria"] := "Combinatorics"
        m["Formas de elegir r elementos entre n"] := "Ways to choose r items out of n"
        m["Elegidos r"] := "Chosen r"
        m["Sucesiones"] := "Sequences"
        m["Términos y suma de una sucesión"] := "Terms and sum of a sequence"
        m["Aritmética (se suma)"] := "Arithmetic (add)"
        m["Geométrica (se multiplica)"] := "Geometric (multiply)"
        m["Primer término"] := "First term"
        m["Razón"] := "Ratio"
        m["Cantidad de términos"] := "Number of terms"
        m["Azar"] := "Random"
        m["Cambiá cualquier dato o tocá «Generar» para otra tirada"] := "Change any value or click “Generate” for another roll"
        m["Repetidos"] := "Repeats"
        m["Sin repetir"] := "No repeats"
        m["Con repetidos"] := "With repeats"
        m["Generar"] := "Generate"
        m["Factores primos"] := "Prime factors"
        m["¿Es primo?"] := "Is it prime?"
        m["Sí"] := "Yes"
        m["Cantidad de divisores"] := "Number of divisors"
        m["Suma de divisores"] := "Sum of divisors"
        m["Divisores"] := "Divisors"
        m["Completá el número"] := "Fill in the number"
        m["En decimal"] := "In decimal"
        m["Hasta 999.999.999.999"] := "Up to 999,999,999,999"
        m["Copiar todo en un renglón"] := "Copy all on one line"
        m["En mayúsculas"] := "In capitals"
        m["Combinaciones (no importa el orden)"] := "Combinations (order doesn't matter)"
        m["Variaciones (importa el orden)"] := "Permutations (order matters)"
        m["Combinaciones con repetición"] := "Combinations with repetition"
        m["Variaciones con repetición"] := "Permutations with repetition"
        m["Permutaciones de n"] := "Permutations of n"
        m["Primeros términos"] := "First terms"
        m["Escribí al menos dos números"] := "Type at least two numbers"
        m["Máximo común divisor"] := "Greatest common divisor"
        m["Mínimo común múltiplo"] := "Least common multiple"
        m["Fracción"] := "Fraction"
        m["Número mixto"] := "Mixed number"
        m["Porcentaje"] := "Percentage"
        m["Exactitud"] := "Accuracy"
        m["Exacta"] := "Exact"
        m["Ese número romano está mal escrito"] := "That Roman numeral is badly written"
        m["En números"] := "In numbers"
        m["En romanos"] := "In Roman numerals"
        m["No alcanzan los números para no repetir"] := "There are not enough numbers to avoid repeats"
        m["Ordenados"] := "Sorted"
        m["Calculadora"] := "Calculator"
        m["Básica"] := "Standard"
        m["Científica"] := "Scientific"
        m["Programador"] := "Programmer"
        m["Gráficas"] := "Graphing"
        m["Conversor"] := "Converter"
        m["Monedas"] := "Currencies"
        m["Ecuaciones"] := "Equations"
        m["Estadística"] := "Statistics"
        m["Finanzas"] := "Finance"
        m["Fechas"] := "Dates"
        m["Geometría"] := "Geometry"
        m["Física y hogar"] := "Physics and home"
        m["Informática"] := "Computing"
        m["Herramientas"] := "Tools"
        m["Cortado"] := "Cut"
        m["Siempre"] := "Always"
        m["Ir"] := "Go"
        m["Funciones"] := "Functions"
        m["Constantes"] := "Constants"
        m["Grados"] := "Degrees"
        m["Radianes"] := "Radians"
        m["Gradianes"] := "Gradians"
        m["Historial"] := "History"
        m["Todavía no hay cuentas"] := "No calculations yet"
        m["Historial borrado"] := "History cleared"
        m["asen, acos, atan…  (con 2ⁿᵈ)"] := "asen, acos, atan…  (with 2ⁿᵈ)"
        m["redondear(x`; decimales)"] := "redondear(x`; decimals)  round"
        m["frac(x)  parte decimal"] := "frac(x)  decimal part"
        m["mcd(a`; b)  máximo común divisor"] := "mcd(a`; b)  greatest common divisor"
        m["mcm(a`; b)  mínimo común múltiplo"] := "mcm(a`; b)  least common multiple"
        m["prom(a`; b`; …)  promedio"] := "prom(a`; b`; …)  average"
        m["azar(desde`; hasta)  entero"] := "azar(from`; to)  random whole number"
        m["grados(rad)  a grados"] := "grados(rad)  to degrees"
        m["radianes(°)  a radianes"] := "radianes(°)  to radians"
        m["raizn(índice`; x)"] := "raizn(index`; x)  nth root"
        m["φ  número áureo"] := "φ  golden ratio"
        m["c  velocidad de la luz (m/s)"] := "c  speed of light (m/s)"
        m["g  gravedad estándar (m/s²)"] := "g  standard gravity (m/s²)"
        m["G  gravitación (N·m²/kg²)"] := "G  gravitation (N·m²/kg²)"
        m["R  gases (J/mol·K)"] := "R  gas constant (J/mol·K)"
        m["qₑ  carga elemental (C)"] := "qₑ  elementary charge (C)"
        m["mₑ  masa del electrón (kg)"] := "mₑ  electron mass (kg)"
        m["mₚ  masa del protón (kg)"] := "mₚ  proton mass (kg)"
        m["ε₀  permitividad (F/m)"] := "ε₀  permittivity (F/m)"
        m["atm  atmósfera (Pa)"] := "atm  atmosphere (Pa)"
        m["Coma  (1.234,56)"] := "Comma  (1.234,56)"
        m["Punto  (1,234.56)"] := "Point  (1,234.56)"
        m["Tu versión de Windows no lo admite: se usa Sólido"] := "Your Windows version doesn't support it: Solid is used"
        m["Dibujado por la calculadora con tu fondo de pantalla"] := "Drawn by the calculator using your wallpaper"
        m["Origen del efecto"] := "Effect source"
        m["Todos los materiales, menos Sólido, muestran tu fondo desenfocado"] := "All materials except Solid show your blurred wallpaper"
        m["Automático elige lo mejor para cada material"] := "Automatic chooses the best for each material"
        m["Agranda o achica textos y botones"] := "Makes text and buttons bigger or smaller"
        m["Separador decimal"] := "Decimal separator"
        m["1.250 se lee como mil doscientos cincuenta"] := "1.250 reads as one thousand two hundred fifty"
        m["1,250 se lee como mil doscientos cincuenta"] := "1,250 reads as one thousand two hundred fifty"
        m["Decimales del resultado"] := "Result decimals"
        m["Automático muestra hasta 15 cifras"] := "Automatic shows up to 15 digits"
        m["Separar los miles"] := "Thousands separator"
        m["Copiar al calcular"] := "Copy when calculating"
        m["Cada resultado va directo al portapapeles"] := "Each result goes straight to the clipboard"
        m["Actualizar monedas al entrar"] := "Update currencies on entering"
        m["Trae las cotizaciones de internet al abrir la sección"] := "Gets the rates from the internet when opening the section"
        m["Ventana e historial"] := "Window and history"
        m["La última que usé"] := "The last one I used"
        m["Al abrir, mostrar"] := "On opening, show"
        m["La sección con la que arranca la calculadora"] := "The section the calculator starts with"
        m["Atajo global Ctrl+Alt+C"] := "Global shortcut Ctrl+Alt+C"
        m["Muestra u oculta la calculadora desde cualquier programa"] := "Shows or hides the calculator from any program"
        m["Iniciar con Windows"] := "Start with Windows"
        m["La abre al encender la computadora"] := "Opens it when the computer starts"
        m["Deja la calculadora encima de las demás ventanas (Ctrl+T)"] := "Keeps the calculator above other windows (Ctrl+T)"
        m["Recordar el historial"] := "Remember history"
        m["Lo conserva al cerrar la calculadora"] := "Keeps it when closing the calculator"
        m["Atajos de teclado"] := "Keyboard shortcuts"
        m["Calcular (otra vez repite la operación)"] := "Calculate (again repeats the operation)"
        m["Borrar todo"] := "Clear all"
        m["Cambiar el signo"] := "Change sign"
        m["Copiar el resultado y pegar"] := "Copy the result and paste"
        m["Deshacer"] := "Undo"
        m["Mostrar u ocultar el historial"] := "Show or hide history"
        m["Cambiar de modo"] := "Change mode"
        m["Pasar al campo siguiente"] := "Go to the next field"
        m["Clic derecho"] := "Right-click"
        m["Copiar una fila del historial o de una base"] := "Copy a row from history or a base"
        m["Ese atajo ya está en uso"] := "That shortcut is already in use"
        m["Windows no permitió el cambio"] := "Windows didn't allow the change"
        p.Push(["^No reconozco «(.*)»$", "I don't recognize “$1”"])
        p.Push(["^Falta completar «(.*)»$", "Fill in “$1”"])
        p.Push(["^Dígito «(.*)» no válido en base (\d+)$", "Digit “$1” is not valid in base $2"])
        p.Push(["^No entra en (\d+) bits$", "It doesn't fit in $1 bits"])
        p.Push(["^No llegaron los valores del dólar( \(error (\d+)\))?\. Se usa el valor de referencia$", "The dollar values didn't arrive$1. The reference value is used"])
        p.Push(["^(.+): un entero de (.+) a (.+)$", (m) => Tr(m[1]) ": a whole number from " m[2] " to " m[3]])
        p.Push(["^La ecuación (\d+) necesita 4 números$", "Equation $1 needs 4 numbers"])
        p.Push(["^Integral de (.+) a (.+)$", "Integral from $1 to $2"])
        p.Push(["^(.+) MB por segundo$", "$1 MB per second"])
        p.Push(["^«(.*)» debe ser mayor que cero$", (m) => "“" Tr(m[1]) "” must be greater than zero"])
        p.Push(["^Las filas de (.+) no tienen el mismo largo$", "The rows of $1 don't have the same length"])
        p.Push(["^(\d+) valores$", "$1 values"])
        p.Push(["^X tiene (\d+) valores e Y tiene (\d+)$", "X has $1 values and Y has $2"])
        p.Push(["^El (.+) % de (.+)$", "$1 % of $2"])
        p.Push(["^(.+) más (.+) %$", "$1 plus $2 %"])
        p.Push(["^(.+) menos (.+) %$", "$1 minus $2 %"])
        p.Push(["^(.+) sobre (.+)$", "$1 out of $2"])
        p.Push(["^De (.+) a (.+)$", "From $1 to $2"])
        p.Push(["^(.+) es el (.+) % de$", "$1 is $2 % of"])
        p.Push(["^Cuota (\d+)$", "Installment $1"])
        p.Push(["^Interés (.+)   ·   Capital (.+)   ·   Saldo (.+)$", "Interest $1   ·   Principal $2   ·   Balance $3"])
        p.Push(["^(-?\d+) (año|años), (-?\d+) (mes|meses) y (-?\d+) (día|días)$", (m) => m[1] (m[2] = "año" ? " year, " : " years, ") m[3] (m[4] = "mes" ? " month and " : " months and ") m[5] (m[6] = "día" ? " day" : " days")])
        p.Push(["^(.+) y (\d+) días$", "$1 and $2 days"])
        p.Push(["^(.+)  \(lunes a viernes, sin contar feriados\)$", "$1  (Monday to Friday, not counting holidays)"])
        p.Push(["^(.+)  \((\w+), faltan (\d+) (día|días)\)$", (m) => m[1] "  (" Tr(m[2]) ", " m[3] (m[4] = "día" ? " day" : " days") " to go)"])
        p.Push(["^«(.*)» no existe en base (\d+)$", "“$1” doesn't exist in base $2"])
        p.Push(["^En base (\d+)$", "In base $1"])
        p.Push(["^Término (\d+)$", "Term $1"])
        p.Push(["^Aproximada, error (.+)$", "Approximate, error $1"])
        p.Push(["^Memoria: (.*)$", "Memory: $1"])
        p.Push(["^Copiado: (.*)$", "Copied: $1"])
        p.Push(["^Función (\d+): (.*)$", "Function $1: $2"])
        p.Push(["^Actualizado el (.+)  ·  DolarApi, Bluelytics y ExchangeRate-API \(exchangerate-api\.com\)$", "Updated on $1  ·  DolarApi, Bluelytics and ExchangeRate-API (exchangerate-api.com)"])
        p.Push(["^Compra (.+)   Venta (.+)$", "Buy $1   Sell $2"])
        p.Push(["^(.+) en todas las monedas$", (m) => m[1] " in all currencies"])
        p.Push(["^Muestra 1(.)000(.)000 en lugar de 1000000$", "Shows 1$1000$2000 instead of 1000000"])
        p.Push(["^Cateto (\w)$", "Leg $1"])
        p.Push(["^([^()]+) \(([^()]+)\)$", (m) => (t := Tr(m[1])) == m[1] ? m[0] : t " (" m[2] ")"])
        p.Push(["^Acrílico de Windows (\d+) \(compilación (\d+)\)$", "Windows $1 acrylic (build $2)"])
        p.Push(["^Esta versión de Windows \(compilación (\d+)\) no lo tiene: se usa el propio$", "This Windows version (build $1) doesn't have it: the app's own glass is used"])
        p.Push(["^Listo: se actualizó a la versión (.+)$", "Done: updated to version $1"])
        p.Push(["^GitHub no respondió bien \((.+)\)\. Probá más tarde$", "GitHub didn't respond properly ($1). Try again later"])
        p.Push(["^Hay una versión nueva, la (.+)\. Tocá el botón de arriba para actualizar$", "Version $1 is out. Click the button at the top to update"])
        p.Push(["^Versión (.+) disponible$", "Version $1 available"])
        p.Push(["^Versión (.+)$", "Version $1"])
        p.Push(["^Última búsqueda: (.+)$", "Last check: $1"])
        p.Push(["^Actualizar a la (.+)$", "Update to $1"])
        p.Push(["^Algo falló y quedó anotado: (.*)$", "Something went wrong and was logged: $1"])
        p.Push(["^Los cambios se aplican al instante y quedan guardados\.  ·  Versión (.+)$", "Changes apply instantly and are saved.  ·  Version $1"])
        p.Push(["^(\d+) %$", "$1 %"])
    }
}
;;IDIOMA-FIN
