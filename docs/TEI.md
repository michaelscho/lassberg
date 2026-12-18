# TEI-Documentation

## Überblick: Aufbau einer Briefdatei

Jeder Brief (`data/letters/lassberg-letter-<ID>.xml`) kodiert dieselbe Korrespondenz auf zwei
Ebenen, die konsistent zueinander gehalten werden müssen:

1. **`<teiHeader>`** — strukturierte Metadaten: Absender/Empfänger mit Datum
   (`<correspDesc>`/`<correspAction>`), eine flache, nach CMIF-Vokabular sortierte Liste
   aller im Brief erwähnten Entitäten (`<note type="mentioned">`), sowie das
   `<revisionDesc>` mit dem Bearbeitungsstand des Briefes (Statusleiter
   `draft → done → reviewed → published`, s. Abschnitt „Statusmodell").
2. **`<text><body>`** — der Brieftext in bis zu vier Fassungen als `<div>`s, von denen nur eine
   die Inline-Auszeichnung (`<rs>`) trägt.

Diese beiden Ebenen sind redundant, aber bewusst: `<note type="mentioned">` erlaubt es
Werkzeugen (correspSearch, CMIF-Aggregatoren), Personen/Orte/Werke eines Briefes zu lesen, ohne
den Fließtext parsen zu müssen; `<rs>` im Fließtext verankert dieselbe Information an der
Textstelle, an der sie tatsächlich vorkommt. **Jeder Schlüssel (`@key`), der im Fließtext als
`<rs>` verwendet wird, muss daher auch als `<ref>` in `<note type="mentioned">` auftauchen, und
umgekehrt** — mit Ausnahme des Absenders/Empfängers, der nur dann zusätzlich im Fließtext/als
Notiz erscheint, wenn er dort auch tatsächlich namentlich erwähnt wird (z. B. in der
Unterschriftszeile), nicht allein aufgrund seiner Rolle in `<correspAction>`.

### Lizenz und Editionsvermerk im Kopf (seit 2026-12-11)

Die Lizenz steht in `<publicationStmt>` hinter einem `<authority>`, weil TEI `<availability>` nur nach
einer herausgebenden Stelle erlaubt. Der Vermerk zur Textgrundlage steht in
`<notesStmt><note type="edition">`:

```xml
<publicationStmt>
    <authority>Bridging the Gap: Die Laßberg-Korrespondenz</authority>
    <availability>
        <licence target="https://creativecommons.org/licenses/by/4.0/">CC BY 4.0</licence>
    </availability>
</publicationStmt>
<notesStmt>
    <note type="edition">Textfassung auf Basis der Transkription in Transkribus, …</note>
</notesStmt>
```

893 Briefdateien haben diese Form. 232 ältere Dateien haben nur `<publicationStmt><p>…</p></publicationStmt>`
ohne Lizenzangabe, was ebenfalls gültig ist. Die Briefseite zeigt den Vermerk und die Lizenz am Ende
der Metadatenspalte, `<authority>` zeigt sie nicht. Geprüft wird gegen `tei_all.rng`. Am 2026-12-11
waren 1106 von 1125 Briefdateien gültig.

### Die vier `<div>`-Fassungen

| Rolle | Enthält `<rs>`-Markup? | `@type` | `@resp` |
|---|---|---|---|
| Diplomatische Transkription (Originalorthographie) | **Ja — einzige Fassung mit Markup** | `original` oder `print` — s. u. | `#transkribus #MiS` oder `ocr` |
| Normalisierte/modernisierte Fassung | Nein (reiner Text) | `normalized` | `GPT3.5`, `#GPT4`, `#check-letter-annotations`, `#claude` |
| Englische Übersetzung | Nein | `translation` | `#GPT4`, `#check-letter-annotations`, `#claude` |
| Deutsche Zusammenfassung | Nein | `summary` | `#GPT4`, `#check-letter-annotations`, `#claude` |

Nicht jeder Brief hat bereits alle vier Fassungen — Normalisierung/Übersetzung/Zusammenfassung
werden in einem späteren Pipeline-Schritt ergänzt (siehe `CLAUDE.md`). Das Fehlen einzelner
`<div>`s ist daher kein Kodierungsfehler.

Die Transkriptions-Fassung ist am Inhalt zu erkennen (sie enthält `<rs>`), nicht primär am
`@type`-Wert — aber `@type` und `@resp` sind hier trotzdem bedeutungstragend, nicht nur technisch:

- **`<div type="original" resp="#transkribus #MiS">`** — diplomatische Transkription **der
  Handschrift selbst**: Ausgangsbasis war ein Manuskript-Scan, per Transkribus-HTR erkannt und von
  `#MiS` korrigiert. Enthält i. d. R. `<pb n="…" corresp="../pagexml/…"/>`- und
  `<lb xml:id="…" n="…" corresp="…"/>`-Elemente, die die tatsächliche Zeilenaufteilung der
  Handschrift aus dem Transkribus-Export widerspiegeln (48 von 58 Briefen dieser Gruppe haben
  `<lb>`; das Fehlen bei den übrigen ist noch nicht nacherfasst, kein Bedeutungsunterschied).
- **`<div type="print" resp="ocr">`** — **keine** Transkription der Handschrift, sondern eine
  Texterfassung per OCR aus der gedruckten Edition, die in `<sourceDesc><msDesc><additional>
  <surrogates>` als `<bibl type="printed">` verzeichnet ist (i. d. R. Johannes Meyers
  Alemannia-Abdruck des Laßberg-Pupikofer-Briefwechsels, über Google Books erschlossen). Enthält
  **nie** `<lb>`, da die Drucklineation nichts mit der Zeilenaufteilung der Handschrift zu tun hat
  und keine erfasst wurde.

Beide Gruppen tragen dieselbe `<msDesc>`-Struktur (Aufbewahrungsort der Handschrift **und**
gedruckte Vorlage stehen nebeneinander in `<sourceDesc>`) — der Unterschied liegt einzig darin,
*welche* der beiden Quellen für die vorliegende Transkription tatsächlich abgetippt/erkannt wurde.
`@type`/`@resp` am `<div>` sind daher die primäre Quelle der Wahrheit hierfür, `<lb>`-Präsenz ist
das korroborierende Signal. Bei Unklarheit gilt: `resp="ocr"` → `type="print"`, nie `type="original"`.

**Zwei Textzeugen in einer Datei (seit 2026-12-11):** Hat ein Brief eine Transkription der Handschrift
und liegt zusätzlich der OCR-Text des Drucks vor, dann steht `<div type="original">` an erster Stelle
und trägt als einzige Fassung das Markup. Der Drucktext folgt als letztes `<div type="print" resp="ocr">`
ohne `<rs>`-Auszeichnung. Er dient der Prüfung der Transkription und wird auf der Website nicht
angezeigt, weil alle Auswertungen die erste Transkriptions-Fassung nehmen. Bisher gilt das für
`lassberg-letter-1532.xml`, dessen Drucktext der Import zuvor an die Datei von Brief 1531 angehängt
hatte, und für die vier Horner-Briefe 0593, 0606, 0712 und 0838 (Auszüge bei Blümner 1891).

**Drucktexte aus Einzelbrief-Scans (seit 2026-12-11):** Der gitignorierte Ordner `Briefeditionen/`
enthält Scans gedruckter Editionen. Die Unterordner tragen Harris' Editionsnummer, die Dateien
`NNNN_brief.pdf` die Harrisnummer des Briefs (`<note type="nummer_harris">` im Register). 94 solche
Einzelbriefe sind als `<div type="print" resp="ocr">` mit Status `draft` eingespielt, 90 davon als
neue Datei. Der Text wurde von einem Sprachmodell vom Seitenbild gelesen (`respStmt xml:id="claude"`)
und nicht am Druck geprüft. Übernommen ist nur der Brieftext: Überschriften, Archivangaben, Regesten
und Anmerkungen des Herausgebers fehlen, Anmerkungsziffern im Text sind entfernt, Ergänzungen des
Herausgebers in eckigen Klammern stehen wie gedruckt. Zeilenumbrüche des Drucks sind nicht
verzeichnet, am Zeilenende getrennte Wörter sind zusammengefügt. Die Schreibung folgt dem Druck, auch
dort, wo der Herausgeber modernisiert (Dorneich ab dem zweiten Brief, Binder) oder Laßbergs Umlaute
als Akut setzt (Brunhart: „fúr“, „gemálde“). Die neuen Dateien tragen `opener`, `closer` und
`postscript`, aber keine `<rs>`-Auszeichnung. Der Editionsvermerk nennt den Druck und sagt, wenn der
Druck nur Auszüge bietet. Arbeitsdateien und die Prüfliste liegen in `Briefeditionen/_import/`
(`json/`, `build.py`, `check_json.py`, `import_report.tsv`).

**Worttrennung am Zeilenende (`<lb break="no"/>`, präzisiert 2026-12-11):** Steht ein Trennzeichen
in der Handschrift (`-`, `=`, `⸗`, `¬`), dann bleibt es in der Transkription stehen, und die
Leseansicht fügt das Wort zusammen. Trennt die Handschrift ein Wort ohne Zeichen, oder wurde das
Zeichen nicht transkribiert, dann trägt das `<lb>` das Attribut `break="no"`
(`un <lb break="no" …/>möglich`). Das `<lb>` steht ohne Leerzeichen
zwischen den beiden Worthälften. Die Briefdateien wurden am 2026-12-11 so bereinigt (167 Stellen in
40 Dateien). Ein Leerzeichen an dieser Stelle bleibt trotzdem ohne Bedeutung, weil alle Auswertungen
es entfernen: die Leseansicht (`letter-to-html.xsl`, Funktionen
`f:before-nobreak` und `f:after-nobreak`), die Textextraktion für Pipeline und Suche
(`scripts/parse_tei.py`, `src/build_search_index.py`) und die Druckfassung
(`scripts/print_edition.py`, mit `.venv-infra/bin/python` aufrufen, weil der Satz mit Fußnoten auf
der Seite WeasyPrint braucht). Die zeilengenaue Ansicht zeigt die beiden Worthälften unverändert
auf zwei Zeilen.

**Zitate in der normalisierten Fassung (Regel vom 2026-11-17):** Lateinische, mittelhochdeutsche
und andere fremdsprachige Zitate bleiben in `<div type="normalized">` wörtlich wie in der
Transkription stehen, auch wenn sie fehlerhaft sind. Normalisiert wird nur der neuhochdeutsche Text
des Briefschreibers. Verse (etwa Wackernagels eigene mittelhochdeutsche Lieder in Brief 1209) werden
übernommen, in der Übersetzung nur als Hinweis vermerkt.

### `<opener>`, `<closer>`, `<dateline>`, `<salute>`, `<signed>`

Anrede, Grußformel/Unterschrift und Orts-/Datumszeile eines Briefes werden mit den dafür
vorgesehenen TEI-Kernelementen ausgezeichnet, statt als Teil des Fließtexts in `<p>` zu verbleiben.
`<opener>` und `<closer>` stehen dabei als Geschwisterelemente von `<p>` innerhalb des
Transkriptions-`<div>` (nicht als deren Kind) — bereits vorhandenes `<rs>`-Markup bleibt davon
unberührt, es wird lediglich eine Ebene tiefer verschachtelt:

| Element | Inhalt |
|---|---|
| `<opener>` | Öffnende Formel eines Briefes (Orts-/Datumszeile und/oder Anrede) |
| `<closer>` | Schließende Formel (Grußformel, Unterschrift, ggf. Orts-/Datumszeile) |
| `<dateline>` | Orts-/Datumszeile, unabhängig davon ob sie am Anfang oder Ende steht |
| `<salute>` | Anrede- bzw. Grußformeltext selbst |
| `<signed>` | Unterschrift am Briefende |
| `<address>` | Äußere Adresszeile des Absenders selbst (Empfängertitel/-name/-ort als Briefkopf, z. B. "Seiner Hochwohlgeboren dem Herrn Baron … zu Eppishausen."), Kind von `<opener>` — zu unterscheiden von `<fw type="docket">`, das eine *fremde*, später hinzugefügte Rückvermerk-Notiz ist, s. u. |
| `<postscript>` | Nachschrift nach `<closer>` (enthält ihrerseits wieder `<p>`) — z. B. `lassberg-letter-1131.xml`, wo nach der Unterschrift noch ein "Ex mandato speziali..."-Zusatz folgt |

Beispiel (Ende von `lassberg-letter-0952.xml`, Brief endet mit Grußformel, Unterschrift und
nachgestellter Orts-/Datumszeile):

```xml
<p>… Von der <rs type="bibl" key="../register/lassberg-literature.xml#lassberg-literature-0009"
    >Chronik Heinrichs von Klingenberg</rs> scheint sie bestimmt verschieden zu sein.</p>
<closer>
    <salute>Genehmigen Sie, hochwohlgeborner, geehrtester Herr, die Versicherung wahrer
    Hochachtung und steter Dienstfertigkeit, mit der ich die Ehre habe zu sein Ihr
    ergebenster</salute>
    <signed><rs type="person" key="../register/lassberg-persons.xml#lassberg-correspondent-0179"
        >Pupikofer</rs></signed>.
    <dateline><rs type="place" key="../register/lassberg-places.xml#lassberg-place-0025"
        >Bischofszell</rs>, den <date when="1824">20 Dec. 1824</date></dateline>.
</closer>
```

Beispiel für einen `<opener>` mit kombinierter Orts-/Datumszeile und Anrede (Briefanfang, Muster
aus `lassberg-letter-1044.xml`):

```xml
<opener>
    <dateline><rs type="place" key="../register/lassberg-places.xml#lassberg-place-0043"
        >Eppishausen</rs> am <date when="1825-11-04">4. Nov. 1825</date></dateline>.
    <salute>Mein verertester Herr!</salute>
</opener>
<p>… Fließtext …</p>
```

Beispiel für `<address>` als Briefkopf vor der eigentlichen Anrede (`lassberg-letter-1154.xml`):

```xml
<opener>
    <address>Seiner Hochwohlgeboren dem Herrn Baron <rs type="person"
        key="../register/lassberg-persons.xml#lassberg-correspondent-0373">von
        Laßberg</rs> zu <rs type="place"
        key="../register/lassberg-places.xml#lassberg-place-0043">Eppishausen</rs>.</address>
    <salute>Hochwohlgeborener Herr und Gönner!</salute>
</opener>
```

Diese Auszeichnung wird **nicht** in einem separaten Massen-Durchlauf nachgetragen, sondern
schrittweise dort ergänzt, wo `check-letter-annotations` einen Brief ohnehin prüft — ein Brief ohne
`<opener>`/`<closer>` ist also kein eigenständiger Befund, sondern wird bei der nächsten Prüfung
mit erledigt.

### Archivalische Apparate (`<fw>`, `<add>`)

Manche Briefe tragen neben Laßbergs/des Absenders eigenem Text auch fremde, spätere Zusätze: Archiv-
und Registraturnummern (Seitenzahl des Sammelbandes, Journalnummer, Eingangsnummer des Empfängers),
sowie Vermerke des Empfängers selbst (typischerweise ein knappes "beantw. [Datum]" — wann geantwortet
wurde). Das ist kein Teil des eigentlichen Briefinhalts und gehört daher **nicht** in `<opener>`,
`<closer>` oder `<p>`, auch wenn es unmittelbar neben Datumszeile bzw. Unterschrift auf derselben
Seite steht. Zwei Elemente decken diesen Fall ab, beide als Geschwister von `<opener>`/`<p>`/`<closer>`
innerhalb des Transkriptions-`<div>`:

| Element | Verwendung |
|---|---|
| `<fw type="pageNum">` | Archivische Paginierung des Sammelbandes (nicht die Blattzählung der Handschrift selbst) |
| `<fw type="number">` | Sonstige Registratur-/Journalnummern (Absender- wie Empfängerarchiv) |
| `<fw type="docket">` | Rückvermerk/Dorsalnotiz — meist Ort, Datum und Absendername in Kurzform, oft vom Empfänger zur Ablage wiederholt |
| `<fw type="foreign">` | Zeilen einer ungeprüften Maschinentranskription, die nicht zum Brief gehören: Text anderer Stücke desselben Bandes, den die Zeilenerkennung mit erfasst hat, oder ein Platzhalter der Texterkennung. Sie bleiben bis zur Prüfung am Scan stehen und fehlen in der normalisierten Fassung (bisher nur `lassberg-letter-1764.xml`) |
| `<fw type="docket"><add>…</add></fw>` | Nachträglich hinzugefügter Vermerk, typischerweise die Antwortnotiz des Empfängers ("beantw. …"). `<add>` steht seit 2026-12-11 in einem `<fw type="docket">`, weil TEI `<add>` nicht als Kind von `<div>` erlaubt |

Beispiel (Anfang und Ende von `lassberg-letter-1015.xml` — die Zahlen "1264"/"163."/"No. 85." am
Anfang entsprechen exakt der Archivsignatur aus `msIdentifier`; am Ende wiederholt der Empfänger
Ort/Datum/Absender als Dorsalnotiz und vermerkt sein Antwortdatum):

```xml
<div type="original" resp="…">
    <pb n="1" corresp="…"/>
    <fw type="pageNum">1264</fw>
    <fw type="number">163.</fw>
    <fw type="number">No. 85.</fw>
    <opener>
        <dateline>Constanz am 30 July 1825.</dateline>
    </opener>
    <p>… Fließtext …</p>
    <closer>
        <salute>…</salute>
        <signed><rs type="person" key="…">JvLaßzberg</rs></signed>
    </closer>
    <pb n="4" corresp="…"/>
    <fw type="pageNum">1267.</fw>
    <fw type="docket">Constantz 30. July 1825 Jos. von Laßberg</fw>
    <add>beantw. 6. Aug.</add>
</div>
```

Wie bei `<opener>`/`<closer>` gilt: Diese Auszeichnung wird nur ergänzt, wenn ein Brief ohnehin
geprüft wird — kein separater Nacherfassungs-Durchlauf für den Bestand.

### Kustoden und Streichungen (`<fw type="catch">`, `<del>`)

Ein Kustode (das am Seitenende wiederholte erste Wort der Folgeseite) steht als
`<fw type="catch">` an seiner Stelle vor dem `<pb>`. Das Wort der Folgeseite bleibt im Fließtext.
Eine gestrichene, aber lesbare Stelle steht als `<del>`. Beide Elemente bleiben in der
diplomatischen Fassung und entfallen in der normalisierten Fassung.

```xml
erlaubt die frühere, damals unerlaubte, zu wider<lb break="no" …/><fw type="catch">holen:</fw>
<pb n="2" …/><lb …/>holen: möge Ihnen das Buch …        <!-- lassberg-letter-2080.xml -->

mich durch herren doktor <lb …/><del>Lachmann</del> <rs type="person" key="…#lassberg-correspondent-0495"
    >Maßmann</rs> zu beschenken                          <!-- lassberg-letter-1173.xml -->
```

Eingangs- und Ablagevermerke des Empfängers am Briefkopf („Erhalten durch … am 14 Maerz 1831“,
der Absendername als Ablagevermerk) stehen wie Rückvermerke als `<fw type="docket">` vor dem
`<opener>`, siehe Abschnitt „Archivalische Apparate“.

### Öffentliche und interne Notizen (Regel vom 2026-12-11)

Für Briefe und Register gilt dieselbe Unterscheidung.

- `<note type="commentary">` ist der veröffentlichte Kommentar. Er ist für Leserinnen und Leser
  geschrieben, steht auf Deutsch in ganzen Sätzen und nennt die Sache und ihre Quelle. Er
  erscheint auf der Website (Briefseite als „[Anm.]“, Registerseiten in der Detailansicht), in
  der Druckfassung und im Export. Im Handschriftenregister geht er als `schema:description` in
  den Graphen und in das RDF.
- `<note type="review">` ist die Arbeitsnotiz (Anlass des Eintrags, frühere Verknüpfungen,
  offene Prüfungen, Abrufdaten). Sie erscheint nirgends und wird in einem Datenabzug für die
  Veröffentlichung entfernt.
- `<note type="edition">` im Literaturregister bleibt der öffentliche Hinweis auf Ausgaben.

Eine Notiz ohne `@type` gibt es in den Registern nicht mehr. Die 125 älteren Notizen des
Handschriftenregisters wurden am 2026-12-11 als `review` eingestuft. Ein Kommentar nennt keine
Register-IDs, keine Anlagedaten und keine Bemerkungen zum Arbeitsablauf.

### Kommentare im Brieftext (`<note type="commentary">`)

Muss eine Auszeichnung erläutert werden (unsichere Identifizierung, mögliche Alternative), steht
direkt hinter dem `<rs>` ein `<note type="commentary" resp="…">`. Die Briefseite zeigt ihn als
Marker „[Anm.]“ mit dem Kommentar als Tooltip, nie als Fließtext. Die normalisierte Fassung,
Übersetzung und Zusammenfassung enthalten keine solchen Notizen.

Ist die Identifizierung selbst unsicher, trägt das `<rs>` zusätzlich `cert="low"`, und der
Kommentar nennt den Grund (Beispiel: „Heimenstein“ in lassberg-letter-2363.xml, verknüpft mit
lassberg-place-0317). Ohne `@cert` gilt eine Verknüpfung als gesichert.

```xml
die <rs type="manuscript" key="…#lassberg-witness-0100 …#lassberg-witness-0119">Handschrift</rs><note
    type="commentary" resp="#claude">Verknüpft mit Laßbergs Handschriften des Gauriel und der Minneburg;
    Laßberg kann ebenso eigene Abschriften geschickt haben.</note>     <!-- lassberg-letter-1781.xml -->
```

Mehrere Schlüssel in einem `@key` sind auch bei Handschriften zulässig (wie bei Personen, s. u.).
Eine Handschrift ohne Schlüssel erscheint auf der Briefseite als „Handschrift, nicht identifiziert“.

### Zusätze des Schreibers (`<add place="…">`)

Ein Zusatz, den der Schreiber selbst über der Zeile oder am Rand nachträgt, gehört zum Brieftext und
steht als `<add>` mit `@place` an seiner Stelle im Absatz. `place="above"`, `"below"` und `"inline"`
bleiben auf der Briefseite im laufenden Text, `place="margin"` wird als eigener Block abgesetzt
(Beispiel: Laßbergs senkrecht geschriebene Randnotiz mit den Grüßen der Brüder Grimm in
lassberg-letter-1802.xml). Ein `<add>` ohne `@place` bleibt den Vermerken des Empfängers vorbehalten
(s. o. „Archivalische Apparate“).

### Fremdsprachige Stellen und Zitate (`<foreign>`, `<quote>`) (seit 2026-12-12)

Eine Wendung in einer anderen Sprache als der des Briefes steht in `<foreign xml:lang="…">`. Ein
wörtliches Zitat steht in `<quote>`, bei einem fremdsprachigen Zitat mit `@xml:lang`. Die Quelle
eines Zitats nennt ein Kommentar direkt hinter dem Element. Verwendet werden die Sprachkürzel `la`
(Latein), `gmh` (Mittelhochdeutsch), `goh` (Althochdeutsch), `en`, `fr`, `it` und `grc`.

```xml
<foreign xml:lang="la">homo inglorius</foreign>
<quote xml:lang="la">oblitus eorum, obliviscendus et illis!</quote><note type="commentary"
    resp="#claude">Nach Horaz, Episteln 1,11,9: „oblitusque meorum, obliviscendus et illis“.</note>
```

Ausgezeichnet werden Wendungen und Zitate, die der Schreiber als fremde Sprache einsetzt. Lehnwörter
und Fachwörter, die im Deutsch der Zeit üblich sind (Codex, Manuscript, Professor), bleiben ohne
Auszeichnung. Latinisierte Ortsnamen wie „villa Epponis“ tragen `<foreign>` innerhalb des `<rs>`.
Die Briefseite und die Leseausgabe setzen `<foreign>` und `<quote xml:lang>` kursiv, ein deutsches
`<quote>` bleibt unverändert.

### Verse und Gedichte (`<lg>`, `<l>`) (seit 2026-12-12)

Verse stehen als `<l>` in einem `<lg>`. Ein Verszitat im laufenden Text ist ein `<quote>` mit einem
`<lg>` und bleibt im `<p>`. Ein Gedicht, das der Brief als Ganzes mitteilt, steht als
`<lg type="poem">` zwischen den Absätzen, also als Kind des `<div>`. Es trägt `@n` und `@xml:lang`,
seine Strophen sind `<lg type="stanza" n="…">`. Die Zählung der Vorlage steht als `<label>` am Anfang
der Strophe, bei der ersten Strophe zuerst die Nummer des Gedichts und dann die der Strophe. Die
`<lb/>` der Vorlage bleiben erhalten. Wo ein Vers eine eigene Zeile der Handschrift füllt, steht das
`<lb/>` als erstes Kind im `<l>`.

```xml
<lg type="poem" n="I" xml:lang="gmh">
    <lg type="stanza" n="1">
        <lb/><label>I.</label> <label>1.</label> <l>„Nu muoz ich von dir scheiden:</l>
        <l><lb/>owê der herzenôt!</l>
    </lg>
    <lg type="stanza" n="2">
        <lb/><label>2.</label> <l>Si want ir wîzen hende.</l>
    </lg>
</lg>                                                       <!-- lassberg-letter-1209.xml -->
```

Die Zeilenansicht der Briefseite folgt den Zeilen der Handschrift, die Leseansicht und die
Leseausgabe setzen einen Vers je Zeile, die Strophenzahl vor die Strophe und die Nummer des Gedichts
darüber. Die normalisierte Fassung gibt Verse als Fließtext mit Schrägstrichen wieder, die
Übersetzung übersetzt mittelhochdeutsche Gedichte nicht.

### Beschädigte und unsichere Stellen (`<unclear>`, `<supplied>`, `<gap>`)

`<unclear>` umschließt eine unsichere Lesung. `<gap reason="damage"/>` steht für Text, der durch
Beschädigung verloren ist, `<gap reason="illegible"/>` für eine unlesbare Stelle. Lässt sich der
verlorene Text aus einem älteren Druck ergänzen, steht er in `<supplied>`, und ein Kommentar nennt die
Quelle (Beispiel: die Ergänzungen nach Leitzmann 1916 in lassberg-letter-2214.xml). Auf der Briefseite
erscheinen `<supplied>` in eckigen Klammern und `<gap>` als […].

### Seitengenaue Verweise auf Digitalisate (`<ref target="…">`) (seit 2026-12-12)

Nennt ein Brief eine Seite, Spalte oder Tafel eines Drucks, von dem ein Digitalisat frei zugänglich
ist, umschließt `<ref target="…">` die Stellenangabe und zeigt auf genau diese Seite des Digitalisats.
Der Link wird nur gesetzt, wenn die Seite am Bild geprüft ist. Das `<ref>` steht neben dem `<rs>` des
Werks und nicht darin, weil die Briefseite beide als Link ausgibt.

```xml
das <rs type="object" key="…#lassberg-object-0007">Chorfenster</rs> <ref
    target="https://www.digitale-sammlungen.de/de/view/bsb10501068?page=29">Tab: II. Nº. 6.</ref>
```

Das Digitalisat eines Werks als Ganzes gehört als `<idno>` in den Eintrag des Literaturregisters.

### Verweise auf andere Briefe (`<rs type="letter">`, `<correspContext>`) (seit 2026-12-12)

Erwähnt ein Brief einen anderen Brief, wird die Stelle als `<rs type="letter">` ausgezeichnet. Der
`@key` zeigt auf den Eintrag des Briefregisters. Das gilt für den Brief, auf den geantwortet wird
(„Ir wertes schreiben“), ebenso wie für Briefe Dritter („Uhland schrieb mir kürzlich“). Ein Brief,
der nicht im Register steht oder nicht erhalten ist, bekommt `key=""` und, wo etwas über ihn bekannt
ist, einen Kommentar. `cert="low"` kennzeichnet eine unsichere Zuordnung.

```xml
<rs type="letter" key="../register/lassberg-letters.xml#lassberg-letter-1952">Ir wertes schreiben</rs>
```

Im Kopf stehen diese Bezüge in `<correspContext>`, direkt hinter `<note type="mentioned">` in der
`<correspDesc>`:

```xml
<correspContext>
    <ref type="replyTo" target="../register/lassberg-letters.xml#lassberg-letter-1786">Wilhelm Wackernagel an Joseph von Laßberg, 23. Juni 1834</ref>
    <ref type="repliedBy" target="../register/lassberg-letters.xml#lassberg-letter-1781">…</ref>
    <ref type="mentioned" target="../register/lassberg-letters.xml#lassberg-letter-1785">Carl Gustav Abel an Joseph von Laßberg, 17. Juni 1834</ref>
</correspContext>
```

`replyTo` nennt den Brief, den dieser Brief beantwortet. Das ist eine editorische Aussage und wird
von Hand gesetzt, auch wenn der Text den beantworteten Brief nicht eigens erwähnt. `repliedBy` und
`mentioned` schreibt `scripts/sync_corresp_context.py` aus den `replyTo`-Angaben aller Dateien und
aus den `<rs type="letter">` im Text. Das Skript ist nach jeder Änderung an Briefverweisen
auszuführen, `make parse` meldet Abweichungen als `rs-letter-context-mismatch`. Die Briefseite zeigt
die Bezüge unter „In the correspondence“ und verlinkt Briefe, von denen die Edition einen Text hat.

Briefverweise stehen nicht in `<note type="mentioned">`, weil CMIF keine Eigenschaft für die
Beziehung zwischen zwei Briefen kennt. `<correspContext>` ist gültiges TEI, wird von correspSearch
aber nicht ausgewertet. `scripts/export_rdf.py --cmif --cmif-context` schreibt die Bezüge zusätzlich
in `rdf/cmif.xml`, der Standardexport lässt sie weg.

### Datierte Ereignisse und Geldbeträge im Text (`<date>`, `<measure>`)

Eine Datumsangabe im Brieftext, die sich auflösen lässt („am 9ten may“, „iarestage der leipziger
schlacht“), steht in `<date when="…">` oder `<date from="…" to="…">`. Ein Geldbetrag kann als
`<measure type="currency">` ausgezeichnet werden. Beide Elemente ändern die Darstellung nicht.

### Mehrere Personen in einer Erwähnung

Nennt eine einzige Textstelle mehrere Registerpersonen zugleich („die Br. Grimm“, „die Grimm“),
trägt das `<rs>` alle Schlüssel in `@key`, durch Leerzeichen getrennt. Im
`<note type="mentioned">` erhält jede Person einen eigenen `<ref>`. Lassen sich die Personen
dagegen einzeln benennen („ein par zwillinge Hildegund und Hildegard“), bekommt jede ihr eigenes
`<rs>`.

```xml
die Verbannung und Verfolgung der <rs type="person"
    key="../register/lassberg-persons.xml#lassberg-correspondent-0170 ../register/lassberg-persons.xml#lassberg-correspondent-0362"
    >Br. Grimm</rs>                                      <!-- lassberg-letter-2080.xml -->
```

`scripts/parse_tei.py` (`bare_ids()`) und `letter-to-html.xsl` werten jeden Schlüssel einzeln
aus. Der Tooltip zeigt dann „Jacob Grimm / Wilhelm Grimm“ und je einen GND-Link. Ältere
Briefe (1779, 1786, 1802, 1857, 1952) führen im `<note type="mentioned">` noch einen einzigen
`<ref>` mit beiden Zielen in `@target`. Das wird ebenfalls korrekt gelesen und beim nächsten
Durchgang durch den Brief auf getrennte `<ref>` umgestellt.

Für Gruppen ohne Registereintrag (etwa „die Gebrüder Schlegel“, solange einer fehlt) wird kein
Sammeleintrag angelegt. Es werden die vorhandenen Einzelpersonen verlinkt, und die fehlende
Person wird über `add-register-entry` ergänzt.

### `<correspAction>` und `<note type="mentioned">`

```xml
<correspDesc xml:id="correspDesc-lassberg-letter-1044">
    <correspAction type="sent">
        <persName key="../register/lassberg-persons.xml#lassberg-correspondent-0373"
            ref="https://d-nb.info/gnd/118778862">Joseph von Laßberg</persName>
        <placeName key="../register/lassberg-places.xml#lassberg-place-0043">Eppishausen</placeName>
        <date when="1825-11-04">04.11.1825</date>
    </correspAction>
    <correspAction type="received">
        <persName key="../register/lassberg-persons.xml#lassberg-correspondent-0179"
            ref="https://d-nb.info/gnd/11565108X">Johann Adam Pupikofer</persName>
    </correspAction>
    <note type="mentioned">
        <ref type="cmif:mentionsBibl" target="../register/lassberg-literature.xml#lassberg-literature-0026">
            <rs>Samlung deutscher Gedichte aus dem XII., XIII. und XIV. Jahrhundert. 3 Bde.</rs>
        </ref>
        <ref type="cmif:mentionsPerson" target="../register/lassberg-persons.xml#lassberg-correspondent-0382">
            <rs>Hartmann von Aue</rs>
        </ref>
        <ref type="cmif:mentionsPlace" target="../register/lassberg-places.xml#lassberg-place-0043">
            <rs>Eppishausen</rs>
        </ref>
    </note>
</correspDesc>
```

`<persName>`/`<placeName>` in `<correspAction>` tragen sowohl `@key` (Verweis auf den passenden
Registereintrag) als auch, sofern der Registereintrag selbst einen `@ref` (GND- oder
Wikidata-URL) besitzt, denselben `@ref` noch einmal direkt am Element. `<note type="mentioned">`
verwendet das [CMIF-Vokabular](https://encoding-correspondence.bbaw.de/v1/CMIF.html#c-4-2) mit
vier `@type`-Werten: `cmif:mentionsPerson`, `cmif:mentionsPlace`, `cmif:mentionsBibl` und seit
2026-12-12 `cmif:mentionsObject` für Gegenstände mit einem Eintrag in `lassberg-objects.xml`. Auch
für die Kategorie der Handschriften-/Druckexemplare wird `cmif:mentionsBibl` verwendet (s.
u.), da CMIF keine eigene Kategorie für Textzeugen kennt; die Unterscheidung Werk vs. Exemplar
ergibt sich dann aus dem Zielregister (`lassberg-literature.xml` vs. `lassberg-manuscripts.xml`).

Körperschaften stehen in den Briefdateien als `cmif:mentionsPerson`, weil sie im Personenregister
geführt werden. Der CMIF-Export (`make cmif`, `rdf/cmif.xml`) gibt sie als `cmif:mentionsOrg` aus.
Er schreibt die Erwähnungen aller Briefe als `<note><ref type="cmif:mentions…" target="…">` und nimmt
nur Einträge mit einer Normdaten-URI auf (GND, Wikidata, bei Werken die erste URL unter `<idno>`,
bei Handschriften die Seite im Handschriftenportal). Verweise auf andere Briefe stehen nicht hier,
sondern in `<correspContext>` (s. o. „Verweise auf andere Briefe“).

### `<revisionDesc>` als Bearbeitungsstatus — das Statusmodell (seit 2026-07-12)

Das Statusmodell hat **drei Achsen mit je genau einem handgepflegten Ort**; alles andere wird
abgeleitet (validiert/synchronisiert durch `scripts/sync_letter_status.py`, `make status`):

**Achse 1 — Textquelle** (Briefdatei, `div/@type`): `original` = Transkription der Handschrift
(vom Scan, via Transkribus), `print` = OCR-Text aus der gedruckten Edition. Bereits vorhanden,
unverändert; steuert das Quellen-Badge der Briefseite.

**Achse 2 — Bearbeitungsstand** (Briefdatei, `revisionDesc/listChange/change/@status`), als
aufsteigende Leiter; der **letzte** Eintrag ist der aktuelle Stand:

| Status | Bedeutung | Wer setzt ihn |
|---|---|---|
| `draft` | Kodierung automatisch erzeugt oder in Arbeit (Transkribus-Export, Roh-OCR) | Pipeline/Bearbeiter |
| `done` | Markup vom Bearbeiter abgeschlossen | Bearbeiter |
| `reviewed` | Kodierung geprüft — **das Publikationstor** | Bearbeiter oder `check-letter-annotations`-Skill |
| `published` | Online publiziert | **nur** `scripts/sync_letter_status.py --publish`, nie von Hand |

Gilt für Transkriptionen **und** OCR-Texte gleichermaßen — ein OCR-Brief kann `reviewed` und
`published` sein (z. B. wenn kein Scan existiert und der Druck die legitime Textgrundlage ist).

```xml
<revisionDesc>
    <listChange>
        <change when="2023-08-01" who="#MiS" status="draft">File created and preprocessed automatically</change>
        <change when="2023-11-22" who="#MiS" status="done">Finished markup</change>
        <change when="2026-07-10" who="#check-letter-annotations" status="reviewed">Checked via check-letter-annotations skill (...)</change>
        <change when="2026-07-12" who="#sync-letter-status" status="published">Published online</change>
    </listChange>
</revisionDesc>
```

Der `reviewed`-Eintrag ist zugleich der Prüfnachweis (wann, von wem) und wird auf der Briefseite
als „Encoding reviewed …" angezeigt. Bei der Priorisierung von Nacharbeiten zuerst nach Briefen
filtern, deren letzter Status `draft` ist.

**Achse 3 — Publikationsstand** (Gesamtregister `lassberg-letters.xml`,
`correspDesc/@change`) — ein **abgeleiteter** Wert, den `sync_letter_status.py --write` aus den
Achsen 1+2 berechnet; von Hand wird er nicht gepflegt:

| Wert | Bedeutung |
|---|---|
| `in_register` | Brief erfasst, keine Briefdatei vorhanden |
| `preview_transcription` / `preview_print` | Briefdatei existiert, noch nicht publiziert — Seite ist als **Preview** online (mit Warnbanner, kein „Full Letter Page"-Button) |
| `online_transcription` / `online_print` | publiziert (letzter Dateistatus `published`), Quelle laut Suffix |

Zusätzlich trägt jeder Registereintrag die handgepflegte `<note type="scan">` mit den Werten
`none` (kein Scan bekannt), `internal` (Scan vorhanden, z. B. Transkribus/Archivlieferung, aber
keine öffentliche URL) oder `online` (öffentliches Digitalisat; dann muss
`<note type="url_facsimile">` gefüllt sein). Regel: Briefe ohne Scan, aber mit gedruckter
Edition, dürfen dauerhaft als OCR-Text (`*_print`) publiziert werden.

**Workflow**: Kodierung abschließen (`done`) → prüfen lassen (`reviewed`, z. B. via
`check-letter-annotations`) → `python scripts/sync_letter_status.py --publish lassberg-letter-XXXX`
(hängt den `published`-Eintrag an und aktualisiert das Register) → Briefseite/Register neu bauen
(`build-website`-Skill). `make status` prüft jederzeit die Konsistenz aller drei Achsen und
meldet Konflikte.

## Das Briefregister `data/register/lassberg-letters.xml`

Das Gesamtregister ist die **einzige Datei, die alle 3268 Briefe erfasst** (die meisten ohne
eigene Briefdatei) und damit die korpusweite Metadatenquelle für Website, Pipeline und
CMIF-Export. Ein Eintrag:

```xml
<correspDesc key="lassberg-letter-0213" ref="https://github.com/.../lassberg-letter-0213.xml" change="in_register">
  <correspAction type="sent">…</correspAction>
  <correspAction type="received">…</correspAction>
  <note type="nummer_harris">1641</note>
  <note type="journalnummer"></note>
  <note type="aufbewahrungsort">Freiburg i.Br.</note>
  <note type="aufbewahrungsinstitution">Universitätsbibliothek</note>
  <note type="signatur">Autograph Nr. 1620</note>
  <note type="url_facsimile" target="…">…</note>
  <note type="scan">online</note>
  <note type="published_in" target="…">…</note>
</correspDesc>
```

**Handgepflegt** (Ergebnis der Archiv-/Literaturrecherche): die beiden `<correspAction>`s, alle
`<note>`-Typen — `nummer_harris` (Nummer im Harris-Register 1991), `journalnummer` (Laßbergs
eigenes Briefjournal), `aufbewahrungsort`/`aufbewahrungsinstitution`/`signatur` (Überlieferung),
`url_facsimile` (öffentliches Digitalisat, mit `@target`), `scan`
(`none` | `internal` | `online`, s. Statusmodell Achse 3), `published_in` (Drucknachweis).
Vereinzelt kommen `comment`, `iiif_manifest`, `iiif_canvas` hinzu. Leere Notes bleiben als leere
Elemente stehen (Pipeline liest sie als „unbekannt", nicht als leeren String).

**Unsichere Datierung** (seit 2026-12-08): Das Datum eines Briefes bleibt in `@when` das
überlieferte Datum, auch wenn es zweifelhaft ist, weil CMIF an `<date>` nur `@when`, `@from`, `@to`,
`@notBefore` und `@notAfter` kennt und kein `@cert`. Der Zweifel steht an drei Stellen. Im Register
nennt der Text des `<date>` die Alternative in eckigen Klammern, und ein
`<note type="dating" resp="#MiS">` begründet sie und enthält das alternative Datum als
`<date when="…" cert="low">`. Die Website zeigt daraus „6 June 1834 (possibly 6 July 1834)". In der
Briefdatei trägt das `<date>` im `<correspAction>` und in der `<dateline>` `cert="low"`. Hat sich
der Schreiber vermutlich verschrieben, steht in der `<dateline>` zusätzlich
`<choice><sic>…</sic><corr cert="low" resp="#MiS">…</corr></choice>`, gefolgt von einem
`<note type="commentary">`. Die Briefseite zeigt nur den Wortlaut des `<sic>`.

```xml
<!-- lassberg-letters.xml, Brief 1781 -->
<date when="1834-06-06">1834-06-06 [möglicherweise 1834-07-06]</date>
<note type="dating" resp="#MiS">… vom <date when="1834-07-06" cert="low">6. Juli 1834</date> stammen könnte.</note>
<!-- lassberg-letter-1781.xml -->
Sonntags, <date when="1834-06-06" cert="low">6. <choice><sic>Juny</sic><corr cert="low" resp="#MiS">July</corr></choice> 1834</date>
```

**Transkription und Textqualität** (seit 2026-10-23): `<note type="transcription">` hält fest, dass
zu einem Brief ein Volltext existiert, von wem er stammt (`@subtype`) und wie verlässlich er ist
(`@ana`). Höchstens ein Vermerk je `subtype`; beide können nebeneinander stehen.

```xml
<note type="transcription" subtype="own" ana="gt">Transkription der Edition (Transkribus), Ground Truth; Dokument 9985431</note>
<note type="transcription" subtype="external" ana="silver" target="https://digital.blb-karlsruhe.de/lassberg/content/titleinfo/8042271">Volltext der Badischen Landesbibliothek Karlsruhe (CC BY 4.0), nicht von der Edition erstellt</note>
```

| `@subtype` | Herkunft | geschrieben von |
|---|---|---|
| `own` | eigene Transkription in der Transkribus-Collection (Dokumentnummer im Text) | `scripts/transkribus/sync_gt.py` (`make transkribus-gt`): alle Dokumente mit Titelpräfix `done_` sind Ground Truth; impliziert einen Scan (`scan` `none` → `internal`) |
| `external` | Volltext, den nicht die Edition erstellt hat: BLB Karlsruhe, ALTO aus dem Laßberg-Nachlass, CC BY 4.0; `@target` = BLB-Datensatz | `scripts/blb/apply_register.py`, nur wenn die BLB-ALTO Text enthält; Bild/ALTO/PAGE lokal in `data/blb/<key>/` (gitignored) |

| `@ana` | Bedeutung |
|---|---|
| `gt` | Ground Truth: jede Zeile am Scan geprüft und korrigiert (für Training/Evaluation verwendbar) |
| `silver` | vollständiger Text, nicht zeilenweise geprüft (BLB-Volltext wie geliefert; vereinzelte Korrekturen ändern daran nichts) |
| `unchecked` | maschinelle Transkription der Edition (Kraken + gemini-4-argon), die niemand am Scan geprüft hat; nur bei `subtype="own"` |

**Maschinelle Transkriptionen** (seit 2026-12-07): `scripts/htr/import_production.py` (`make htr-import`)
liest `data/Transkriptionen_Production.zip` (gitignored, Produktionslauf vom 2026-11-28) und legt für
jeden Registerbrief ohne Briefdatei eine Briefdatei an. Beim ersten Lauf waren das 839 Briefe. Eine
solche Datei ist an `<div type="original" resp="#kraken #gemini">` zu erkennen. Sie enthält den
Text mit `<pb>` und `<lb>` je Seite und Zeile, aber keine `<rs>`-Auszeichnung und keine normalisierte,
übersetzte oder zusammengefasste Fassung, und ihr `revisionDesc` steht auf `draft`. Neun dieser Dateien
(0593, 1257, 1312, 1318, 1319, 1330, 1532, 1764, 1849) wurden am 2026-12-11 am ungeprüften Text
ausgezeichnet und um Strukturelemente sowie die normalisierte, übersetzte und zusammengefasste Fassung
ergänzt (`resp="#claude"`). Ihr Text ist weiterhin nicht am Scan geprüft, der Status bleibt `draft`,
und `import_production.py` überschreibt eine Datei mit `<rs>` nicht mehr. `<pb corresp>`
verweist auf die PageXML-Datei in `data/pagexml/<ID>/`, `<lb corresp>` auf die `TextLine` darin, wenn
die Textzeile einer PageXML-Zeile genau entspricht. Eine Handschriftenseite, für die Gemini keinen
Text geliefert hat, steht als `<gap reason="not-transcribed" unit="page" quantity="1"/>` im Text
und im Registervermerk (11 Briefe). Im Register schreibt das Skript
`<note type="transcription" subtype="own" ana="unchecked">` und setzt `scan` von `none` auf
`internal`. Der Publikationsstand wird dadurch `preview_transcription`. Die Briefseite zeigt statt des
üblichen Preview-Banners einen roten Hinweis „Machine transcription, not checked", das Register das
Badge „Maschinell, ungeprüft". Das Skript überschreibt nur Dateien, die es selbst geschrieben hat
(`--force`), und lässt Einträge mit einem `own`-Vermerk anderer Qualität unberührt.

**Zweiter Maschinenlauf vom 2026-12-18** (`scripts/htr/gemini_rerun.py`, `scripts/htr/import_rerun.py`):
Der Produktionslauf hatte Briefe mit Ground Truth oder einem älteren Gemini-Text in Transkribus
übersprungen. Für die 31 betroffenen Briefe Laßbergs an Elisabeth zu Fürstenberg wurde der Text mit
gemini-4-carbon über die Batch API neu erkannt. Das Modell erhielt neben dem Bild zwei Entwürfe als
unzuverlässige Hilfe: die Lesung des Kraken-Modells `dh-unibe/kraken-german-xix-blb-v1` (lokal
gelaufen, liefert auch die Zeilen) und den Transkribus-Text von German Genius. Die Dateien sind
genauso aufgebaut wie die des Produktionslaufs (`resp="#kraken #gemini"`, `ana="unchecked"`,
PageXML in `data/pagexml/<ID>/` mit dem Gemini-Text auf den Kraken-Zeilen), nur Modell, Entwürfe und
Datum im Header unterscheiden sich. Eine Seite wird nur übernommen, wenn ihr Text mit einem der
Entwürfe übereinstimmt (Ähnlichkeit ≥ 55) oder kürzer als 40 Zeichen ist, weil Gemini auf sehr
blassen Seiten flüssigen Text erfindet. 0071, 0076 und 0077 haben ein `done_`-Dokument in
Transkribus. Die Website zeigt für sie trotzdem den Gemini-Text, und `sync_gt.py` überspringt Briefe,
deren Datei eine Maschinentranskription enthält. Eine Seite eines zweiten Exemplars
(`Digitalisate_sortiert/<ID>/quelle.json` nennt eine andere Quelle als für Seite 1) wird nicht
übernommen.

**Lesereihenfolge**: Einige Briefe an Elisabeth wurden nicht in Lesereihenfolge gescannt, meist lag
ein innerer Doppelbogen beim Scannen im äußeren (Scans 1, 2, 7, 8 = Bogen I). `scripts/htr/reorder_pages.py`
stellt die Seitenblöcke in der Briefdatei in Lesereihenfolge (13 Briefe, jede Seitenfuge am Text
geprüft) und zählt `pb/@n` in Lesereihenfolge. Welcher Scan zu einer Seite gehört, sagt
`pb/@corresp` (`<ID>_NNN.xml`, NNN = Scannummer), so bleiben Bild und PageXML zugeordnet. Die PageXML
wird nicht verändert. Die `lb/@xml:id` behalten die Scannummer, sie sind nur Bezeichner.
`build/htr/import_report.tsv` nennt je Brief die QA-Flags des Laufs, fehlende Seiten und ob das
Registerdatum im Text vorkommt (`date_in_text` = `none` ist ein Hinweis auf einen falschen oder
unvollständigen Scan, aber kein Beweis, weil Jahreszahlen oft abgekürzt geschrieben sind). Wer einen
solchen Brief am Scan korrigiert hat, ändert `resp` auf `#MiS`, ergänzt einen `change`-Eintrag und
setzt den Registervermerk auf die dann zutreffende Qualität.

Kein Vermerk heißt: keine Aussage (z. B. Transkribus-Dokumente ohne `done_`). Beide Skripte
ergänzen oder aktualisieren nur, sie entfernen nichts; `sync_gt.py` meldet Briefe, die in
Transkribus kein `done_` mehr tragen, und Titel, die es keinem Registereintrag zuordnen kann
(Liste: `build/transkribus/done_documents.tsv`). Ein BLB-Text, der vollständig korrigiert wurde,
bekommt `ana="gt"` von Hand. Der Vermerk ist **kein** Bearbeitungs- oder Publikationsstand:
`@change` bleibt `in_register`, solange es keine eigene Briefdatei gibt. `make status` prüft
`subtype`, `@ana`, bei `external` `@target` und `scan=online`, bei `own` `scan` ≠ `none`.

**Maschinell geschrieben, nie von Hand ändern**: `@change` — der abgeleitete Publikationsstand
(`scripts/sync_letter_status.py --write`, Details im Abschnitt „Statusmodell").

## Zusammenfassung: `@type`-Werte für `<rs>` im Fließtext

| `@type` | Zielregister | Wenn kein Registereintrag existiert |
|---|---|---|
| `person` | `data/register/lassberg-persons.xml` | `key=""` lassen, nicht erfinden |
| `place` | `data/register/lassberg-places.xml` | `key=""` lassen, nicht erfinden |
| `bibl` | `data/register/lassberg-literature.xml` (das **Werk**, nicht das Exemplar) | `key=""` lassen |
| `manuscript` | **Handschriften:** `data/register/lassberg-manuscripts.xml` (`<msDesc>`, s. u.); **Urkunden/Druckexemplare:** `bibl type="charter"` in `lassberg-literature.xml` (das Zielregister ergibt sich aus dem Key) | `key=""` lassen |
| `object` | `data/register/lassberg-objects.xml` (Gegenstände ohne Textinhalt: Gemälde, Kronen, Altartafeln, Fenster) | `key=""` lassen |
| `letter` | `data/register/lassberg-letters.xml` (ein anderer Brief, s. o. „Verweise auf andere Briefe“) | `key=""` lassen, Kommentar wenn der Brief nicht erhalten ist |
| `misc` | kein Register | immer `key=""` |

Für Organisationen/Körperschaften gibt es **kein eigenes Register und keinen eigenen
`<rs>`-Typ** — sie werden als `<person>`-Einträge mit `@gender="CorporateBody"` im
Personenregister geführt (s. Abschnitt „Personen"), entsprechend mit `<rs type="person">`
ausgezeichnet. Vereinzelt im Bestand vorkommendes `<rs type="organisation">` ist keine gültige
Kategorie, sondern sollte auf `type="person"` mit Verweis auf einen `CorporateBody`-Eintrag
korrigiert (oder, falls kein Eintrag existiert, als „noch nicht im Register" vermerkt) werden.

Eine Institution wird mit ihrem eigenen Eintrag verknüpft und nicht mit dem Ort, an dem sie sitzt
(Regel vom 2026-12-12). „die universität“ in einem Brief aus Basel verweist auf die Universität
Basel, „auf der wasserkirche“ auf die Stadtbibliothek Zürich, „bibl: z: Basel“ auf die Öffentliche
Bibliothek der Universität Basel. Steht der Ortsname im Wortlaut, bleibt er als `<rs type="place">`
innerhalb des `<rs type="person">` der Institution ausgezeichnet. Eigene Einträge haben die
Universitäten Basel, Zürich, Bern und Göttingen, ihre Bibliotheken, die Stadtbibliothek Zürich und
das Basler Pädagogium, ebenso Verlage und Buchhandlungen.

Eine Adresse, die ein Brief nennt („S. Johann 31.“, „zum grünen Helm. N. 415.“), ist ein
`<rs type="place">` mit einem eigenen Ortseintrag für die Straße, die Vorstadt oder das Haus, sofern
sich die Lage bestimmen lässt. Der Eintrag trägt Koordinaten und, wo vorhanden, die Wikidata-URI,
und ein Kommentar im Brief nennt die heutige Adresse. Hausnummern einer alten Zählung, die sich nicht
auf ein heutiges Haus umrechnen lassen, bleiben im Eintrag der Straße.

## Personen
Zentraler Bestandteil der Brieferschließung sind die an der Korrespondenz beteiligten Personen. 
Dies betrifft sowohl Absender und Empfänger der Briefe als auch darin genannte Personen.
In den Briefen selbst werden Personen auf drei Wegen ausgezeichnet:

1. als `<persName>` im Element `<correspAction>` der `<correspDesc>`.
2. als `<ref type="cmif:mentionsPerson">` unter Rückgriff auf [CMIF Vokabular](https://encoding-correspondence.bbaw.de/v1/CMIF.html#c-4-2) im Element `<note type="mentioned">` in der `<correspDesc>` gemeinsam mit weiteren genannten Inhalten.
3. als `<rs type="person">` Element im Fließtext des Briefes.

Alle Elemente verweisen durch das Attribut `@key` über eine eindeutige ID auf das interne Personenregister in `data/register/lassberg-persons.xml` (ID-Muster: `lassberg-correspondent-NNNN`, vierstellig, nicht brieflokal sondern korpusweit eindeutig — dieselbe Person hat in jedem Brief denselben Schlüssel). 
Dieses Register wurde zunächst automatisch aus Harris, Martin: Joseph Maria Christoph Freiherr von Lassberg 1770-1855. Briefinventar und Prosopographie. Mit einer
Abhandlung zu Lassbergs Entwicklung zum Altertumsforscher. Die erste geschlossene, wissenschaftlich fundierte Würdigung von Lassbergs Wirken und Werk. Beihefte zum Euphorion Heft 25/C. Heidelberg 1991
erstellt und die dort verzeichneten Personen mit einer ggf. vorhandenen GND Nummer ergänzt. Über diese GND Nummer wurden dann weitere GND-Informationen abgefragt und dem Datensatz hinzugefügt, außerdem wurden ggf. vorhandene weiterführende Infromationen verlinkt.
Insbesondere Standen hier Informationen im Vordergrund, die einen Mehrwert für die Analyse des Gelehrten Netzwerkes Laßbergs aufweisen, so Informationen zu Beruf und Bildungsstand, Geschlecht und Alter.
Unterschieden werden diese Personen über das Attribut `@type="contemporary|historical` in Zeitgenossen (einschließlich Herausgeber mittelalterlicher Texte des 16. und 17. Jahrhunderts), 
mit denen Laßberg in einen diskursiven Austausch - trat sowie historische Persönlichkeiten der antiken und mittelalterlichen Geschichte, die Laßberg als Untersuchungsgegenstände betrachtete - zum Beispiel Hartmann von Aue.
Entsprechend inkludiert der Wert 'historical' auch mythologische Figuren der Geschichte. Geschlechter werden durch das Element `<personGrp>` ausgezeichnet. Das Attribut `@ref` verweist nach Möglichkeit auf eine eindeutige GND-Nummer, ggf. auf eine vorhandene eindeutige URL (z.B. Wikipedia).

```xml                
<person xml:id="lassberg-correspondent-0406" gender="male" ref="https://d-nb.info/gnd/118529560" type="historical">
    <persName type="main">Einhard</persName>
    <education/>
    <occupation>Gelehrter</occupation>
    <occupation>Geschichtsschreiber</occupation>
    <birth when="0770">0770</birth>
    <ref target="https://de.wikipedia.org/wiki/Einhard">https://de.wikipedia.org/wiki/Einhard</ref>
</person>
```

`@gender` kennt neben `male`/`female` auch `none` (für `<personGrp>`, s. u.), `notKnown` (Person
identifiziert, Geschlecht aber nicht ermittelbar) sowie **`CorporateBody`** — dieser Wert markiert
Einträge, die keine natürliche Person, sondern eine **Institution, einen Verlag, eine Behörde oder
einen Verein** repräsentieren (z. B. `Allgemeine Geschichtforschende Gesellschaft der Schweiz`,
`Artaria (Verlag)`, `Badische Amortisationskasse`). Solche Einträge werden trotzdem im
Personenregister geführt und im Text ganz normal als `<rs type="person" key="…">` ausgezeichnet
— es gibt kein separates Organisationsregister. `@ref=""` bzw. `<birth when=""/>` (leeres
Attribut statt fehlendem Element) ist der übliche Platzhalter, wenn ein Wert noch nicht ermittelt
wurde.

`<occupation>` und `<education>` sind freitextliche, nicht kontrollierte deutsche
Berufs-/Bildungsbezeichnungen (z. B. `Historiker`, `Bibliothekar`, `Dr. phil.`) — mehrere
`<occupation>`-Elemente pro Person sind üblich, es existiert kein Verweis auf eine externe
Normdatei für diese Werte.

```xml
<personGrp xml:id="lassberg-correspondent-0415" gender="none" ref="https://de.wikipedia.org/wiki/Neuenburg_(Adelsgeschlecht)" type="historical">
    Neuenburg (Geschlecht)
    <ref target="https://de.wikipedia.org/wiki/Neuenburg_(Adelsgeschlecht)"/>
</personGrp>
```

`<personGrp>` steht für Familien bzw. Adelsgeschlechter als Kollektiv (z. B. „Klingen
(Adelsgeschlecht)", „Herren von Kenzingen") — zu unterscheiden von einer einzelnen benannten
Person mit demselben Nachnamen, die einen eigenen `<person>`-Eintrag erhält.

Eine weitere Form der Auszeichnung betrifft Personen, die als Autoren lediglich über die Nennnung ihrer Werke in Erscheinung treten. Diese werden im Literaturregister (s.u.) als `<author>` ausgezeichnet und über das Attribut `@key` mit dem Personenregister verbunden.

Im Fließtext werden Personen nicht ausschließlich über ihren Eigennamen erwähnt, sondern häufig
auch über eine relationale Beschreibung, sobald sie im Kontext bereits eingeführt sind (z. B.
„seiner Wittwe", „meine Nichte", „meine Schwägerin"). Auch solche Erwähnungen erhalten
`<rs type="person" key="…">`, sofern die gemeinte Person identifizierbar ist:

```xml
die anhaltende Krankheit meines Freundes <rs type="person"
    key="../register/lassberg-persons.xml#lassberg-correspondent-0224">v. Ittner</rs> ...
bin ich mit seiner <rs type="person"
    key="../register/lassberg-persons.xml#lassberg-correspondent-0624">Wittwe</rs>
und <rs type="person"
    key="../register/lassberg-persons.xml#lassberg-correspondent-0625">Tochter</rs>
hier angekommen
```

## Orte

Analog zu den Personen werden auch Orte auf drei Wegen ausgezeichnet:

1. als `<placeName>` im Element `<correspAction>` (Absendeort des Briefes).
2. als `<ref type="cmif:mentionsPlace">` im Element `<note type="mentioned">`.
3. als `<rs type="place">` im Fließtext.

Alle drei verweisen über `@key`/`@target` auf `data/register/lassberg-places.xml` (ID-Muster:
`lassberg-place-NNNN`). Das Ortsregister ist deutlich schlanker aufgebaut als das Personenregister
und kennt keine `contemporary`/`historical`-Unterscheidung:

```xml
<place xml:id="lassberg-place-0001">
    <placeName ref="https://www.wikidata.org/wiki/Q14274">Aarau</placeName>
    <location>
        <geo ana="wgs84">47.4,8.05</geo>
    </location>
    <desc type="wikidata">Hauptstadt des Kantons Aargau</desc>
</place>
```

`<placeName>` trägt den Wikidata-Link direkt als `@ref` (nicht als separates `<ref>`-Kindelement
wie im Personenregister). `<location><geo ana="wgs84">` speichert die Koordinaten im Format
`Breitengrad,Längengrad` (WGS84, kommasepariert). `<desc type="wikidata">` ist eine optionale, aus
Wikidata übernommene Kurzbeschreibung und nicht bei jedem Eintrag vorhanden.

Wie bei Personen gilt: Historische Gebietsbezeichnungen, die heute keiner modernen Verwaltungseinheit
mehr entsprechen (z. B. „Schwaben", „Asien" als Herkunftsregion), werden trotzdem als eigener
`<place>`-Eintrag geführt, sofern sie im Korpus wiederholt referenziert werden.

## Literatur
Zentrales Ziel der Erschließung sind die in der Korrespondenz erwähnten Texte, da sie einen Einblick in die diskursiven Netzwerke in Laßbergs Umfeld ermöglichen.
Analog zur Erschließung der Personen und Orte erfolgt sie auf den Ebenen der 
1. `<correspDesc>` als `<ref type="cmif:mentionsBibl">` unter Rückgriff auf [CMIF Vokabular](https://encoding-correspondence.bbaw.de/v1/CMIF.html#c-4-2) im Element `<note type="mentioned">`.
2. als `<rs type="bibl">` im Fließtext des Briefes.

Auch hier wird durch ein `@key`Attribut auf das Literaturregister verwiesen (ID-Muster:
`lassberg-literature-NNNN`), in dem die Titel entsprechend verzeichnet und durch das Attribut `@type` in `historicalSource|contemporaryPublication` differenziert sind. Ein dritter Wert, `unknown`, markiert Werke, die bislang nicht sicher identifiziert werden konnten (Platzhaltertitel „Unbekannt").
Diese Unterscheidung geschieht, um zwischen den zeitgenössischen Diskursen und der Rezeption bestimmter Ausgaben, die in den Briefen genannt werden, sowie der eigentlichen Mittelalterlichen Quelle zu unterscheiden.
Allerdings ist diese Unterscheidung in vielen Fällen nicht ohne weiteres möglich und Bedarf weiterer Untersuchung im Verlauf des Projekts. ANgegeben werden, so möglich, jeweils Autor oder Editor des Werkes im Element `<author>`, 
das im Projektverlauf näher differenziert werden muss. Dann erfolgt die Titelnennung in `<title>`, der Veröffentlichungsort in `pubPlace>` sowie das Datum der veröffentlichung in `<date>`. 
Bei historischen Quellen enthalten diese Elemente das vermutete Entstehungsdatum bzw. den vermuteten Entstehungsort. Die Elemente `<author>` und `<pubPlace>`verweisen außerdem über ein `@key`Attribut auf das Personen- und Ortsregister.
Nach Möglichkeit der der Eintrag durch einen Identifier in `<idno>` angegeben, etwa durch eine VD16, VD17 oder VD18 Nummer oder der RI-OPAC URL. Bei Quellen wird auf eine bestehende www.queschichtsquellen.de URL zurück gegriffen.

```xml
<bibl xml:id="lassberg-literature-0011" type="contemporaryPublication">
    <author key="">Zapf, Georg W.</author>
    <title>Monumenta Anecdota Historiam Germaniae Illustrantia</title>
    <pubPlace key="">Augsburg</pubPlace>
    <date>1785</date>
    <idno type="contemporaryPublication">VD18-90029372</idno>
</bibl>
```

`<idno>` wird im Bestand mit unterschiedlichen `@type`-Werten je nach Herkunft der Kennung
verwendet:

| `idno/@type` | Bedeutung |
|---|---|
| `vd16`, `vd17`, `vd18` | Verzeichnis der im deutschen Sprachraum erschienenen Drucke des 16./17./18. Jahrhunderts (`vd16` bislang nicht im Bestand verwendet, aber vorgesehen) |
| `gw` | Gesamtkatalog der Wiegendrucke (Inkunabeln, Drucke bis ca. 1500; bislang nicht im Bestand verwendet, aber vorgesehen) |
| `gnd` | Gemeinsame Normdatei (Werk-/Normdatensatz) |
| `handschriftencensus` | Verweis auf [handschriftencensus.de](https://handschriftencensus.de) (mittelalterliche deutschsprachige Handschriften) |
| `geschichtsquellen` | Verweis auf [geschichtsquellen.de](https://geschichtsquellen.de) (Repertorium „Geschichtsquellen des deutschen Mittelalters") |
| `riopac` | Verweis auf den RI-OPAC (Regesta Imperii) |
| `googlebooks` | Digitalisat bei Google Books |
| `doi` | Digital Object Identifier (bislang nicht im Bestand verwendet, aber vorgesehen) |
| `uri` | generischer, sonst nicht kategorisierbarer Persistent-Identifier |
| `kalliope` | Verweis auf den [Kalliope-Verbundkatalog](https://kalliope-verbund.info) (Nachlässe, Autographen) |
| `mdz` | Digitalisat der Münchener DigitalisierungsZentrum (Bayerische Staatsbibliothek) |
| `dnb` | Katalogeintrag der Deutschen Nationalbibliothek (nicht zu verwechseln mit `gnd`, dem Normdatensatz) |
| `hathitrust` | Digitalisat bei HathiTrust |
| `bsb`, `bsbink` | Katalog-/Inkunabel-Signatur der Bayerischen Staatsbibliothek |
| `istc` | Incunabula Short Title Catalogue |
| `worldcat` | WorldCat-Verbundkatalog |
| `bavarikon` | Digitalisat/Objekt bei [bavarikon.de](https://www.bavarikon.de) |
| `archive` | Digitalisat bei archive.org |
| `dmgh` | Digitale MGH (Monumenta Germaniae Historica) |
| `varia` | sonstige, nicht weiter kategorisierte externe Verweise (mit Abstand am häufigsten verwendet) |

Die Basisliste ist in `src/enrich_bibl_register.py` (`IDNO_TYPES`) kodifiziert — dort allerdings
mit `opac-ri` statt `riopac` benannt; **im Bestand wird durchgängig `riopac` verwendet**, das ist
die maßgebliche Schreibweise. Die zusätzlichen Typen ab `kalliope` sind (Stand Juli 2026) noch
nicht in `IDNO_TYPES` nachgetragen, aber bereits in Gebrauch (siehe
`data/register/lassberg-literature.COMBINED.csv`) — bei Gelegenheit dort ergänzen.

### `@ana="projected"` — angekündigte, aber nicht verifizierbar erschienene Werke

Briefe erwähnen gelegentlich Publikationsprojekte, die zum Zeitpunkt des Briefes erst geplant,
angekündigt oder um Beiträge/Subskribenten beworben werden (z. B. ein Verleger, der um Material für
ein noch ungeschriebenes Sammelwerk bittet). Das ist ein anderer Fall als `type="unknown"`: Dort
wissen wir nicht, *welches* Werk gemeint ist; hier wissen wir es genau, können aber (noch) nicht
bestätigen, dass das Projekt je als fertige Publikation erschienen ist.

Für diesen Fall wird `@ana="projected"` auf das `<bibl>`-Element gesetzt, zusätzlich zum
inhaltlich zutreffendsten `@type`-Wert (meist `contemporaryPublication`, da als Publikation
angekündigt). Ein `<note type="review">` hält fest, welche Recherche zur Verifikation
unternommen wurde (und erfolglos blieb) — das unterscheidet einen recherchierten Fehlschlag von
einem noch gar nicht untersuchten Eintrag:

```xml
<bibl xml:id="lassberg-literature-NNNN" type="contemporaryPublication" ana="projected">
    <author key="…">…</author>
    <title>[im Brief angekündigter/beworbener Projekttitel]</title>
    <idno type="varia">-</idno>
    <note type="review" resp="…">Als Projekt/Subskriptionswerbung in Brief NNNN (Datum) erwähnt;
        Recherche (GND, VD16-18, WebSearch) ergab keinen Beleg für eine tatsächlich erschienene
        Publikation. Quelle: …, bestätigt YYYY-MM-DD.</note>
</bibl>
```

Wichtig: `@ana="projected"` beschreibt den **Rechercheausgang**, nicht automatisch den
historischen Zustand zum Briefdatum — stellt sich später (in diesem oder einem späteren Brief,
oder durch weitere Recherche) heraus, dass das Werk doch erschienen ist, wird der Eintrag zu einem
regulären Eintrag ausgebaut (Verlag, Erscheinungsjahr, `idno` etc. ergänzt) und `@ana="projected"`
entfernt; ein Hinweis auf den ursprünglichen Ankündigungskontext kann in der `<note>` verbleiben.
Beispiel für diesen Übergang: `lassberg-literature-0223` — in `lassberg-letter-0993.xml` (1825)
warb der Buchhändler Dalp noch um Beiträge zu einer unbetitelten Projektidee
("Beschreibung aller Ritterburgen der Schweiz"); die Recherche konnte das Werk aber bereits
eindeutig mit der 1828–1839 erschienenen, unter Gustav Schwab herausgegebenen Publikation *Die
Schweiz in ihren Ritterburgen und Bergschlössern* identifizieren (an der auch der Briefautor
Pupikofer später als Beiträger mitwirkte) — der Eintrag wurde deshalb direkt regulär angelegt,
ohne den Umweg über `@ana="projected"`.

### Drei Ebenen: Werk, Ausgabe, Exemplar

Literaturerwähnungen in den Briefen liegen faktisch auf drei unterschiedlichen Ebenen, die beim
Kodieren häufig durcheinandergehen, weil der Brieftext selbst meist nicht klar zwischen ihnen
unterscheidet: dem **Werk** als solchem (z. B. „der Tristan"), einer **konkreten Ausgabe/Edition**
dieses Werks (z. B. „Gottfried von Straßburgs Tristan in der Ausgabe von Hagen/Büsching") oder
einem **einzelnen physischen Exemplar** dieser Ausgabe bzw. einer Handschrift (z. B. „mein
Exemplar, das ich Ihnen sende"). Alle drei werden unterschiedlich kodiert, aber im selben
Literaturregister bzw. im Handschriftenregister (Handschriften) bzw. Literaturregister (Urkunden/Druckexemplare) geführt:

| Ebene | Kodierung | Merkmale |
|---|---|---|
| **Werk** (abstrakt) | `<bibl>`/`<biblStruct type="work">` in `lassberg-literature.xml` | nur Titel + Normdaten (GND-Filter `type:Work`), **kein** `<pubPlace>`/`<date>` — die abstrakte Textidentität, unabhängig von einer bestimmten Druck- oder Editionsgeschichte |
| **Ausgabe** (konkrete Edition) | `<bibl>`/`<biblStruct>` (ohne `type="work"`) in `lassberg-literature.xml`, mit `<pubPlace>`/`<date>`/`<idno type="vd16\|vd17\|vd18\|gw\|…">` | das ist bereits der faktische Regelfall der meisten bestehenden Einträge im Register — die meisten heutigen `<bibl>`-Einträge sind, auch wenn `docs/TEI.md` sie bisher unter „Werk" gefasst hat, tatsächlich Ausgaben-Einträge |
| **Exemplar** (physische Kopie) | Handschriften: `<msDesc>` in `lassberg-manuscripts.xml`; Urkunden/Druckexemplare: `<bibl type="charter">` in `lassberg-literature.xml` (s. u.) | Handschriften seit 2026-09-30 im eigenen Register (revidiert die Regelung vom 2026-07-14) |

In der Praxis lässt sich diese Zuordnung selten mechanisch aus dem Brieftext ableiten — ob eine
Erwähnung das Werk allgemein, eine bestimmte Ausgabe oder ein konkretes Exemplar meint, erfordert
Lektüre des Kontexts (wird zurückgesendet? wird eine Signatur/ein Bibliotheksort genannt? wird nur
der Werktitel genannt?). Bei Unsicherheit gilt dieselbe Regel wie bei der Entitätsverlinkung
generell: die spezifischste **belegbare** Ebene wählen, nicht raten — im Zweifel eher auf der
Werk-Ebene verorten und die genauere Zuordnung offenlassen, statt eine Ausgabe oder ein Exemplar
zu erfinden, das sich aus dem Text nicht sicher ergibt.


**Ausgabe nicht sicher bestimmbar (Regel vom 2026-11-17):** Ist nur plausibel, aber nicht belegt,
welche Ausgabe gemeint ist, zeigt das `<rs>` auf den Werkeintrag. Die vermutete Ausgabe steht dort
als `<note type="edition">` mit Beleg und Briefnummer. Beispiel: „Eggen und Sigenot“ in
`lassberg-letter-1741.xml` → `lassberg-literature-0236` (Eckenlied) und `-0191` (Sigenot), jeweils
mit Note auf Laßbergs Drucke von 1832 bzw. 1830. Erst wenn die Ausgabe belegt ist, bekommt sie einen
eigenen Eintrag, und der Schlüssel wird umgestellt.

**Autor und Herausgeber (seit 2026-12-08):** `<author>` nennt den Verfasser des Textes, `<editor>`
den Herausgeber einer Ausgabe, einer Sammlung oder einer Zeitschrift. Eine Ausgabe eines
mittelalterlichen Textes hat deshalb beides, zum Beispiel Hartmann von Aue als `<author>` und Karl
Lachmann als `<editor>` beim Gregorius von 1838. Übersetzer und Bearbeiter stehen als
`<editor role="translator">`. Ist der Verfasser nicht bekannt, bleibt `<author key=""/>` leer. Es
gibt keinen Verweis auf den Personeneintrag „Unbekannt“. Die Pipeline schreibt daraus
`AUTHORED_BY` (`schema:author`) und `EDITED_BY` (`schema:editor`).

**Beziehungen zwischen Einträgen (seit 2026-12-08):** `<relatedItem type="partOf" target="#…"/>`
verbindet einen Teil mit seinem Gesamtwerk (Teile des Lesebuchs, ein Beitrag in einem Sammelband).
`<relatedItem type="printedIn" target="#…"/>` verbindet einen Werkeintrag mit dem Druck, in dem
der Text erschienen ist und über den die Briefe sprechen, zum Beispiel Waltharius und Ruodlieb
(`-0107`, `-0108`) mit den „Lateinischen Gedichten“ von Grimm und Schmeller (`-0146`). Die Seite
und der Beleg stehen in einer `<note type="edition">`.

## Handschriften- und Druckexemplare, Urkunden (Textzeugen)

Laßbergs Briefe kreisen zu einem großen Teil um den Leihverkehr, Abschriften und den Verbleib
konkreter Bücher, Handschriften und Urkunden — nicht nur um Werke im abstrakten Sinn. Beispiele aus
dem Korpus: „ich schreibe wirklich das Breviarium dieser Handschrift ab", „könnten Sie mir wohl
eine Abschrift der Urkunde verschaffen", „ich sende Ihnen das einzige Exemplar vom III. Bande des
Liedersaales, das ich bei Handen habe". In allen diesen Fällen ist nicht der Text als solcher
gemeint (der ggf. bereits im Literaturregister erfasst ist), sondern ein **bestimmtes,
identifizierbares physisches Exemplar** — eine Handschrift in einer bestimmten Bibliothek mit
eigener Signatur, ein bestimmtes Druckexemplar (ggf. mit Provenienz, Anmerkungen, Randglossen),
oder eine einzelne Urkunde, die selbst kaum je eine sinnvolle Werk/Ausgabe/Exemplar-Dreiteilung
hat (sie *ist* meist beides zugleich — Text und Textzeuge in einem).

Diese Unterscheidung Werk/Exemplar entspricht der aus der Handschriften- und Editionskunde
bekannten Unterscheidung zwischen Text und **Textzeuge** (engl. *witness*).

**Seit 2026-09-30** gilt (revidiert die Festlegung vom 2026-07-14):

- **Handschriften** (Codex, Fragment, Sammelhandschrift) stehen im eigenen Register
  `data/register/lassberg-manuscripts.xml` als schlanke `<msDesc>` in einer `<listBibl>`
  (ID-Muster `lassberg-witness-NNNN`). Die Katalogbeschreibung selbst liefert das
  Handschriftenportal (HSP, `altIdentifier type="hsp"`), sie wird nicht im Register dupliziert.
- **Urkunden und Druckexemplare** bleiben `<bibl type="charter">` in `lassberg-literature.xml`
  (Regelung vom 2026-07-14, s. u.).

### Auszeichnung im Brief

**Seit 2026-11-17** heißt der `@type`-Wert im Brieftext `manuscript` (vorher `witness`). `witness`
bezeichnet in TEI den Textzeugen einer kritischen Edition; in den Briefen geht es aber um konkrete
Gegenstände (Codices, Fragmente, Urkunden), oft ohne Bezug auf ein bestimmtes Werk. Umgestellt wurden
349 Stellen in 136 Briefen. Unverändert bleiben die Register-IDs (`lassberg-witness-NNNN`), die
RDF-URIs und der interne Entitätstyp `witness` in `build/`, `graph/` und `json/explore/`, damit
bestehende Verweise stabil bleiben. Code, der `<rs>` auswertet (`letter-to-html.xsl`,
`scripts/manuscripts/apply_proposals.py`), akzeptiert beide Werte.

Im Fließtext: `<rs type="manuscript" key="…">`. Nur in der Transkriptions-`div`
(`type="original"` oder `type="print"`). In `<note type="mentioned">` einmal pro Handschrift und
Brief `<ref type="cmif:mentionsBibl">` (CMIF kennt keine eigene Kategorie für Textzeugen).

```xml
Nun bin ich doch frohe, daß der <rs type="manuscript"
    key="../register/lassberg-manuscripts.xml#lassberg-witness-0001"
    resp="#manuscript-scan">Colmarer liedercodex</rs> wieder aufgefunden ist.

<!-- note type="mentioned" -->
<ref type="cmif:mentionsBibl" target="../register/lassberg-manuscripts.xml#lassberg-witness-0001"
    ><rs>Kolmarer Liederhandschrift</rs></ref>
```

Regeln:

1. **`manuscript` = eine bestimmte, identifizierbare Handschrift**, egal ob über den Namen
   („Weingartner Codex"), die Signatur („Cod. pal. 357"), den Besitzer („Neukirchs Hs.") oder den
   Aufbewahrungsort genannt. Pronomen und Anaphern werden nicht ausgezeichnet.
2. **Werk vs. Handschrift:** „das Nibelungenlied" → `rs type="bibl"`. „meine Handschrift der
   Nibelungen" → `rs type="manuscript"`. Nicht verschachteln; der Werkbezug steht im Register
   (`msItem/title/@key`).
3. **Unspezifische Nennungen** („eine alte Handschrift", „einige Pergamentblätter") werden nicht
   ausgezeichnet. Ist eine Handschrift spezifisch, aber nicht identifizierbar: `key=""`.
4. **Urkunden und Druckexemplare** bleiben `rs type="manuscript"` mit Key auf einen
   `bibl type="charter"` im Literaturregister.
5. Bestehendes `rs type="object"|"misc"|"bibl"`, das eigentlich eine Handschrift meint, wird
   **umtypisiert** (`@type` → `manuscript`, `@key` setzen).
6. Maschinell gesetzte oder geänderte `<rs>` tragen `resp="#manuscript-scan"`. Es wird **kein**
   `<change>` in `revisionDesc` geschrieben (das Statusmodell liest den letzten `change/@status`).

Neue Briefe, die nicht über den Scan-Workflow (`scripts/manuscripts/`) gelaufen sind, werden
dort nachgezogen.

### Handschriftenregister (`lassberg-manuscripts.xml`)

Pflicht ist nur `msIdentifier`, alles andere ist optional:

```xml
<listBibl>
    <msDesc xml:id="lassberg-witness-0001">
        <msIdentifier>
            <settlement>München</settlement>
            <repository>Bayerische Staatsbibliothek</repository>
            <idno type="shelfmark">Cgm 4997</idno>
            <altIdentifier type="hsp"><idno>HSP-…</idno></altIdentifier>
            <msName>Kolmarer Liederhandschrift</msName>
        </msIdentifier>
        <msContents><msItem><title key="../register/lassberg-literature.xml#lassberg-literature-NNNN">…</title></msItem></msContents>
        <history><provenance>Sammlung Laßberg (Laßberg-Nr. 174)</provenance></history>
        <note type="commentary">Öffentlicher Kommentar zur Handschrift</note>
        <note type="review">Arbeitsnotiz zu Identifizierung und Quelle</note>
    </msDesc>
</listBibl>
```

- `altIdentifier/@type`: `hsp` (HSP-ID des **Kulturobjekts**), `handschriftencensus`, `gnd`,
  `former` (frühere Signatur, z. B. Laßberg-Nummer). HSP-IDs der Beschreibungen kommen nicht ins
  Register.
- `@ana="needs-review"` bei unsicherer Identifizierung.

Eine Beilage, die einer Handschrift beiliegt und im Brief eigens gemeint ist, bekommt einen eigenen
`<msDesc>`-Eintrag (Regel vom 2026-12-12). Die Signatur ist die der Handschrift mit dem Zusatz
„Beilage n“, und der Eintrag trägt keine HSP-Kennung, weil das Handschriftenportal Beilagen nicht als
eigene Objekte führt. Der Eintrag der Handschrift nennt die Beilagen in `<physDesc><accMat>` mit
einem `<ref target="#…">` auf ihre Einträge. Beispiel sind Laßbergs Abschriften des „Vasnacht
krapffen“ und der „Arzny“, die als Beilage 1 und 2 im Cod. Donaueschingen 267 liegen
(`lassberg-witness-0439` und `-0440` zu `lassberg-witness-0437`). Im Brief verweist das
`<rs type="manuscript">` der Abschrift auf die Beilage und umschließt das `<rs type="bibl">` des Werks.

### Urkunden und Druckexemplare (`type="charter"`, Regelung vom 2026-07-14)

Exemplare/Urkunden sind ein eigener `<bibl>`-Eintrag mit `@type="charter"` in
`data/register/lassberg-literature.xml` (ID-Muster `lassberg-literature-NNNN`).

```xml
<!-- Fließtext -->
Empfangen Sie meinen besten Dank für die abschrift der <rs type="manuscript"
    key="../register/lassberg-literature.xml#lassberg-literature-0227">urkunde von 1222</rs>.

<!-- Registereintrag -->
<bibl xml:id="lassberg-literature-0227" type="charter" ana="needs-review">
    <author key=""/>
    <title>Urkunde von 1222 (betrifft ecclesia Crawalininsis/Erwalininsis)</title>
    <pubPlace key=""/>
    <date>1222</date>
    <idno type="varia">-</idno>
</bibl>
```

Ist der Aussteller/Autor nicht bekannt, bleibt `<author key=""/>` leer statt einen Verweis zu
erfinden.

### Abgrenzung zu `object`/`misc`

`type="manuscript"` gilt für Text tragende Objekte (Handschriften, Drucke, Abschriften, Urkunden).
Für sonstige im Brief erwähnte physische Gegenstände **ohne** (bekannten) Textinhalt — Siegel,
Reliquiare, Alltagsgegenstände — bleibt `type="object"` bzw. `type="misc"` zuständig. Für diese
existiert seit 2026-07-14 ein minimales Register, `data/register/lassberg-objects.xml`
(TEI `<object>`-Elemente mit `<objectIdentifier>`/`<objectName>`/`<desc>`, `xml:id`-Muster
`lassberg-object-NNNN`). `<objectIdentifier>` kann neben `<objectName>` ein
`<idno type="inventory">` mit dem heutigen Standort und der Inventarnummer und ein
`<idno type="wikidata">` tragen. Seit 2026-12-13 enthält das Register 14 Einträge, darunter die
Grabkrone der Königin Anna, die Goldene Altartafel und den Basler Münsterschatz. Aufgenommen wird
ein Gegenstand, der sich als einzelnes Stück oder als bestimmter Bestand benennen lässt. `<desc>` ist
die öffentliche Beschreibung auf der Registerseite `html/objects.html` (`objects.xsl`,
`js/objects.js`) und enthält deshalb keine Register-IDs und keine Arbeitsnotizen, die in
`<note type="review">` gehören. Die Registerseite listet zu jedem Objekt die Briefe, deren Kopf es
nennt, und die Briefseite verlinkt die Objekte der Seitenspalte dorthin. Objekte sind in der
Volltextsuche (`src/build_search_index.py`), aber noch nicht im Graphen und im RDF-Export. Eine
Objekterwähnung mit Registereintrag steht als `<ref type="cmif:mentionsObject">` in
`<note type="mentioned">`. `key=""` bleibt für Objekte ohne Eintrag zulässig, etwa für
Sammelbezeichnungen wie „meine handschriften und bücher“.
