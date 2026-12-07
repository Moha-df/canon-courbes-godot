# Construit presentation/explication.html à partir de outils/explication_modele.html.
# Chaque {{code:fichier:fonction[:debut-fin]}} est remplacé par le code exact de scripts/.
# python outils/generer_explication.py
import html, re
from pathlib import Path

racine = Path(__file__).resolve().parent.parent
modele = (racine / "outils" / "explication_modele.html").read_text(encoding="utf-8")


def extraire(fichier, nom):
    lignes = (racine / "scripts" / fichier).read_text(encoding="utf-8").split("\n")
    debut = next(i for i, l in enumerate(lignes) if re.match(rf"(static )?func {nom}\(", l))
    res = [lignes[debut]]
    for l in lignes[debut + 1:]:
        if l and not l.startswith("\t"):
            break
        res.append(l)
    while res and not res[-1].strip():
        res.pop()
    return res


def colorer(ligne):
    motif = re.compile(r'(#.*$)|("[^"]*")|\b(static|func|var|const|return|if|else|elif|for|in|while|and|or|not)\b|\b(\d+\.?\d*)\b|\b([A-Za-z_]\w*)(?=\()')
    out, dernier = "", 0
    for m in motif.finditer(ligne):
        out += html.escape(ligne[dernier:m.start()])
        cls = "cm" if m.group(1) else "s" if m.group(2) else "k" if m.group(3) else "nb" if m.group(4) else "f"
        out += f'<span class="{cls}">{html.escape(m.group(0))}</span>'
        dernier = m.end()
    return out + html.escape(ligne[dernier:])


def bloc(m):
    fichier, nom, plage = m.group(1), m.group(2), m.group(3)
    lignes = extraire(fichier, nom)
    a, b = (map(int, plage.split("-")) if plage else (1, len(lignes)))
    corps = "".join(f'<div class="l" data-n="{i}"><span class="n">{i}</span><span class="t">{colorer(lignes[i - 1]) or " "}</span></div>'
                    for i in range(a, b + 1))
    return f'<div class="bloc"><div class="fichier">scripts/{fichier} · {nom}</div>{corps}</div>'


page = re.sub(r"\{\{code:([\w.]+):(\w+)(?::(\d+-\d+))?\}\}", bloc, modele)
(racine / "presentation" / "explication.html").write_text(page, encoding="utf-8", newline="")
print("ok", page.count('class="bloc"'), "blocs")
