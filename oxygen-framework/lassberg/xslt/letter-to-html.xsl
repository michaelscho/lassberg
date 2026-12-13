<xsl:stylesheet version="2.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
    xmlns:tei="http://www.tei-c.org/ns/1.0" xmlns:xs="http://www.w3.org/2001/XMLSchema"
    xmlns:f="urn:lassberg:letter-to-html" exclude-result-prefixes="xs f">

    <xsl:include href="site-shell.xsl"/>

    <!-- Output HTML with indentation -->
    <xsl:output method="html" indent="yes"/>

    <!-- The entry of a letter in the letter register -->
    <xsl:function name="f:reg-letter" as="element()?">
        <xsl:param name="id" as="xs:string"/>
        <xsl:sequence select="(document('../../../data/register/lassberg-letters.xml')//tei:correspDesc[@key = $id])[1]"/>
    </xsl:function>

    <!-- "Sender to Recipient, 16 June 1834" for a letter of the register -->
    <xsl:function name="f:letter-label" as="xs:string">
        <xsl:param name="id" as="xs:string"/>
        <xsl:variable name="e" select="f:reg-letter($id)"/>
        <xsl:variable name="unknown" select="('', 'Unbekannt', 'unbekannt')"/>
        <xsl:variable name="from" select="$e/tei:correspAction[@type = 'sent']/tei:persName/normalize-space(.)[not(. = $unknown)]"/>
        <xsl:variable name="to" select="$e/tei:correspAction[@type = 'received']/tei:persName/normalize-space(.)[not(. = $unknown)]"/>
        <xsl:variable name="when" select="normalize-space(($e/tei:correspAction[@type = 'sent']/tei:date)[1]/@when)"/>
        <xsl:variable name="date" select="
            if ($when castable as xs:date) then format-date(xs:date($when), '[D] [MNn] [Y]', 'en', (), ())
            else if (matches($when, '^\d\d\d\d-\d\d$') and concat($when, '-01') castable as xs:date)
            then format-date(xs:date(concat($when, '-01')), '[MNn] [Y]', 'en', (), ())
            else if (matches($when, '^\d\d\d\d$')) then $when else 'undated'"/>
        <!-- alternative date of a possibly misdated letter, as in the head of its own page -->
        <xsl:variable name="altWhen" select="normalize-space(($e/tei:note[@type = 'dating']/tei:date/@when)[1])"/>
        <xsl:variable name="alt" select="
            if ($altWhen castable as xs:date)
            then concat(' (possibly ', format-date(xs:date($altWhen), '[D] [MNn] [Y]', 'en', (), ()), ')') else ''"/>
        <xsl:sequence select="
            if (empty($e)) then $id
            else concat(if (exists($from)) then string-join($from, ' and ') else 'Unknown sender', ' to ',
                        if (exists($to)) then string-join($to, ' and ') else 'an unknown recipient', ', ', $date, $alt)"/>
    </xsl:function>

    <!-- A letter has a page of its own when it has a letter file -->
    <xsl:function name="f:has-page" as="xs:boolean">
        <xsl:param name="id" as="xs:string"/>
        <xsl:sequence select="doc-available(concat('../../../data/letters/', $id, '.xml'))"/>
    </xsl:function>

    <xsl:function name="f:lang-name" as="xs:string">
        <xsl:param name="code" as="xs:string?"/>
        <xsl:sequence select="
            if ($code = 'la') then 'Latin' else if ($code = 'gmh') then 'Middle High German'
            else if ($code = 'goh') then 'Old High German' else if ($code = 'en') then 'English'
            else if ($code = 'fr') then 'French' else if ($code = 'it') then 'Italian'
            else if ($code = 'grc') then 'Greek' else string($code)"/>
    </xsl:function>

    <!-- Main template: match the root TEI element -->
    <xsl:template match="/tei:TEI">
        <!-- Head of the letter, set like the head of a letter in a printed edition:
             correspondents, place and date come from the letter register (the master for
             this data), the shelfmark from the letter file. "Unbekannt" is the register's
             value for an unknown person, place or date. -->
        <xsl:variable name="letterId" select="string(@xml:id)"/>
        <xsl:variable name="regEntry"
            select="document('../../../data/register/lassberg-letters.xml')//tei:correspDesc[@key = $letterId]"/>
        <xsl:variable name="unknown" select="('', 'Unbekannt', 'unbekannt')"/>
        <xsl:variable name="senders"
            select="$regEntry/tei:correspAction[@type = 'sent']/tei:persName/normalize-space(.)[not(. = $unknown)]"/>
        <xsl:variable name="recipients"
            select="$regEntry/tei:correspAction[@type = 'received']/tei:persName/normalize-space(.)[not(. = $unknown)]"/>
        <xsl:variable name="headTitle"
            select="if ($regEntry)
                    then concat(if (exists($senders)) then string-join($senders, ' and ') else 'Unknown sender',
                                ' to ',
                                if (exists($recipients)) then string-join($recipients, ' and ') else 'an unknown recipient')
                    else normalize-space(tei:teiHeader/tei:fileDesc/tei:titleStmt/tei:title)"/>
        <xsl:variable name="when"
            select="normalize-space(($regEntry/tei:correspAction[@type = 'sent']/tei:date)[1]/@when)"/>
        <xsl:variable name="headDateMain"
            select="if ($when castable as xs:date)
                    then format-date(xs:date($when), '[D] [MNn] [Y]', 'en', (), ())
                    else if (matches($when, '^\d\d\d\d-\d\d$') and concat($when, '-01') castable as xs:date)
                    then format-date(xs:date(concat($when, '-01')), '[MNn] [Y]', 'en', (), ())
                    else if (matches($when, '^\d\d\d\d$')) then $when
                    else 'undated'"/>
        <!-- Alternative date of a possibly misdated letter (register: note type="dating" with a
             date inside, see docs/TEI.md "Unsichere Datierung"). -->
        <xsl:variable name="altWhen" select="normalize-space(($regEntry/tei:note[@type = 'dating']/tei:date/@when)[1])"/>
        <xsl:variable name="headDate"
            select="if ($altWhen castable as xs:date)
                    then concat($headDateMain, ' (possibly ', format-date(xs:date($altWhen), '[D] [MNn] [Y]', 'en', (), ()), ')')
                    else $headDateMain"/>
        <xsl:variable name="headPlace"
            select="normalize-space(($regEntry/tei:correspAction[@type = 'sent']/tei:placeName)[1])[not(. = $unknown)]"/>
        <xsl:variable name="headSource"
            select="string-join(((//tei:msIdentifier)[1]/(tei:settlement, tei:repository, tei:idno[@type = 'signature']))/normalize-space(.)[not(. = $unknown)], ', ')"/>
        <html xmlns:tei="http://www.tei-c.org/ns/1.0" lang="en">
            <head>
                <meta http-equiv="Content-Type" content="text/html; charset=UTF-8"/>
                <meta charset="UTF-8"/>
                <meta name="viewport" content="width=device-width, initial-scale=1.0"/>
                <title>
                    <xsl:value-of select="$headTitle"/>
                    <xsl:if test="$regEntry">
                        <xsl:text>, </xsl:text>
                        <xsl:value-of select="$headDate"/>
                    </xsl:if>
                    <xsl:text> | The Laßberg Letters</xsl:text>
                </title>
                <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.2.3/dist/css/bootstrap.min.css"
                    rel="stylesheet"/>
                <script src="https://cdn.jsdelivr.net/npm/bootstrap@5.2.3/dist/js/bootstrap.bundle.min.js"/>
                <!-- Leaflet CSS from CDN -->
                <link rel="stylesheet" href="https://unpkg.com/leaflet/dist/leaflet.css"/>
                <!-- Mirador JS -->
                <script src="https://unpkg.com/mirador@latest/dist/mirador.min.js"></script>
                <!-- Site stylesheet last, so that it overrides Bootstrap as on every other page -->
                <link href="../../css/styles.css" rel="stylesheet"/>
                <xsl:call-template name="site-icons">
                    <xsl:with-param name="base" select="'../../'"/>
                </xsl:call-template>

            </head>
            <body>
                <xsl:call-template name="site-nav">
                    <xsl:with-param name="base" select="'../../'"/>
                    <xsl:with-param name="active" select="'letters'"/>
                </xsl:call-template>

                <header class="page-header letter-head">
                    <div class="container">
                        <p class="page-crumb">
                            <a href="../letters.html">Letters</a>
                            <span class="letter-id" title="Number of the letter in this edition">
                                <xsl:value-of select="replace($letterId, '^lassberg-letter-', '')"/>
                            </span>
                        </p>
                        <h1><xsl:value-of select="$headTitle"/></h1>
                        <xsl:if test="$regEntry">
                            <p class="letter-dateline">
                                <xsl:value-of select="string-join((if ($headPlace) then $headPlace else 'No place', $headDate), ', ')"/>
                            </p>
                        </xsl:if>
                        <xsl:if test="$headSource != ''">
                            <p class="letter-source"><xsl:value-of select="$headSource"/></p>
                        </xsl:if>
                    </div>
                </header>

                <main class="pb-4">
                    <div class="container">
                        <!-- Status banner (docs/TEI.md "Letter status model"): pages exist for
                             every encoded letter (preview tier), but only letters whose latest
                             revisionDesc status is "published" count as reviewed editions. -->
                        <xsl:variable name="latestStatus"
                            select="(/tei:TEI/tei:teiHeader/tei:revisionDesc//tei:change)[last()]/@status"/>
                        <!-- Machine transcriptions (scripts/htr/import_production.py, div/@resp
                             "#kraken #gemini") get their own, more explicit banner for as long
                             as they are not published. -->
                        <xsl:variable name="machineText"
                            select="contains((tei:text//tei:div[@type = 'original'])[1]/@resp, '#gemini')"/>
                        <xsl:if test="$machineText and not($latestStatus = 'published')">
                            <div class="alert alert-danger letter-preview-banner letter-machine-banner" role="alert">
                                <strong>Machine transcription, not checked.</strong> This text was
                                produced automatically from the scan (line segmentation with Kraken,
                                text recognition with Gemini). No editor has compared it with the
                                manuscript, and it carries no annotations. It can contain misreadings,
                                lines in the wrong order, missing pages or pages that belong to
                                another document. Please do not cite it without checking the scan.
                            </div>
                        </xsl:if>
                        <xsl:if test="not($latestStatus = 'published') and not($machineText)">
                            <div class="alert alert-warning letter-preview-banner" role="alert">
                                <strong>Unreviewed working text.</strong> The encoding of this letter
                                has not yet been editorially reviewed
                                (status: <xsl:value-of select="if ($latestStatus) then $latestStatus else 'draft'"/>).
                                The text may contain transcription or OCR errors. Please cite with caution.
                            </div>
                        </xsl:if>

                        <div class="row g-4">
                        <!-- Sidebar: metadata, map, mentioned entities -->
                        <div class="col-lg-4 order-lg-2">
                        <aside class="letter-sidebar">

                        <!-- Metadata Section -->
                        <section id="metadata" class="mb-4">
                            <h2 class="h5">Metadata</h2>
                            <p> <strong>Shelfmark: </strong> <xsl:value-of
                                select="string-join((//tei:msIdentifier)[1]/(tei:settlement, tei:repository, tei:idno[@type = 'signature'])[normalize-space(.) != '']/normalize-space(.), ', ')"/> </p>
                            <xsl:if test="normalize-space(string-join(//tei:msIdentifier/tei:idno[@type = 'register-lassberg'], '')) != ''">
                                <p>
                                    <strong>Register number (Laßberg): </strong>
                                    <xsl:value-of
                                        select="//tei:msIdentifier/tei:idno[@type = 'register-lassberg']"
                                    />
                                </p>
                            </xsl:if>
                            <xsl:if test="normalize-space(string-join(//tei:msIdentifier/tei:idno[@type = 'register-harris'], '')) != ''">
                                <p>
                                    <strong>Register number (Harris): </strong>
                                    <xsl:value-of
                                        select="//tei:msIdentifier/tei:idno[@type = 'register-harris']"
                                    />
                                </p>
                            </xsl:if>

                            <xsl:if test="normalize-space(string-join(//tei:additional/tei:surrogates/tei:bibl/text(), '')) != ''">
                                <p>
                                    <strong>Printed in: </strong>
                                    <a href="{//tei:additional/tei:surrogates/tei:bibl/tei:ref}">
                                        <xsl:value-of
                                            select="//tei:additional/tei:surrogates/tei:bibl/text()"/>
                                    </a>
                                </p>
                            </xsl:if>
                            <xsl:variable name="metadata-doc-id" select="/tei:TEI/@xml:id"/>
                            <xsl:variable name="scan"
                                select="normalize-space(document('../../../data/register/lassberg-letters.xml')//tei:correspDesc[@key = $metadata-doc-id]/tei:note[@type = 'url_facsimile'])"/>
                            <xsl:if test="string-length($scan) &gt; 0">
                                <p>
                                    <strong>Digital facsimile: </strong>
                                    <a href="{$scan}">
                                        <xsl:value-of select="$scan"/>
                                    </a>
                                </p>
                            </xsl:if>
                            <!-- Edition note (notesStmt/note[@type='edition'], in older files
                                 publicationStmt/p) and licence (publicationStmt/availability) -->
                            <xsl:variable name="fileDesc" select="/tei:TEI/tei:teiHeader/tei:fileDesc"/>
                            <xsl:variable name="editionNote"
                                select="$fileDesc/tei:notesStmt/tei:note[@type = 'edition'] | $fileDesc/tei:publicationStmt/tei:p"/>
                            <xsl:variable name="licence" select="$fileDesc/tei:publicationStmt/tei:availability/tei:licence"/>
                            <xsl:if test="normalize-space(string-join($editionNote, '')) != '' or exists($licence)">
                                <div class="letter-edition-note">
                                    <xsl:for-each select="$editionNote">
                                        <p lang="de"><xsl:value-of select="normalize-space(.)"/></p>
                                    </xsl:for-each>
                                    <xsl:if test="exists($licence)">
                                        <xsl:text> Licence: </xsl:text>
                                        <xsl:apply-templates select="$licence[1]"/>
                                    </xsl:if>
                                </div>
                            </xsl:if>
                        </section>

                        <!-- Leaflet Map Section (hidden by the map script when no place has
                             coordinates - see the script near the end of this stylesheet) -->
                        <section id="map" class="mb-4">
                            <h2 class="h5">Places</h2>
                            <div id="mapid"/>
                            <p class="map-legend small text-muted mt-1 mb-0">
                                <span class="legend-dot" style="background:#a03e22"/> place of sending
                                <span class="legend-dot ms-2" style="background:#b57cc0"/> places mentioned
                            </p>
                        </section>

                        <!-- Place of the letter in the correspondence (correspDesc/correspContext,
                             written by scripts/sync_corresp_context.py) -->
                        <xsl:variable name="context" select="//tei:correspDesc/tei:correspContext/tei:ref"/>
                        <xsl:if test="$context">
                            <section id="context" class="mb-4">
                                <h2 class="h5">In the correspondence</h2>
                                <xsl:for-each-group select="$context" group-by="@type">
                                    <h3 class="h6 mt-3">
                                        <xsl:value-of select="
                                            if (current-grouping-key() = 'replyTo') then 'Answers'
                                            else if (current-grouping-key() = 'repliedBy') then 'Answered by'
                                            else 'Letters mentioned'"/>
                                    </h3>
                                    <ul class="list-unstyled small mb-2">
                                        <xsl:for-each select="current-group()">
                                            <xsl:variable name="lid" select="substring-after(@target, '#')"/>
                                            <li class="mb-1">
                                                <xsl:choose>
                                                    <xsl:when test="f:has-page($lid)">
                                                        <a href="{$lid}.html"><xsl:value-of select="f:letter-label($lid)"/></a>
                                                    </xsl:when>
                                                    <xsl:otherwise>
                                                        <xsl:value-of select="f:letter-label($lid)"/>
                                                        <span class="text-muted"> (no text in the edition yet)</span>
                                                    </xsl:otherwise>
                                                </xsl:choose>
                                            </li>
                                        </xsl:for-each>
                                    </ul>
                                </xsl:for-each-group>
                            </section>
                        </xsl:if>

                        <!-- Mentioned entities (from teiHeader note[type=mentioned]) -->
                        <xsl:variable name="mentionedPersons" select="//tei:note[@type='mentioned']/tei:ref[@type='cmif:mentionsPerson']"/>
                        <xsl:variable name="mentionedPlaces" select="//tei:note[@type='mentioned']/tei:ref[@type='cmif:mentionsPlace']"/>
                        <xsl:variable name="mentionedBibl" select="//tei:note[@type='mentioned']/tei:ref[@type='cmif:mentionsBibl'][not(contains(@target, 'lassberg-manuscripts.xml'))]"/>
                        <xsl:variable name="mentionedManuscripts" select="//tei:note[@type='mentioned']/tei:ref[@type='cmif:mentionsBibl'][contains(@target, 'lassberg-manuscripts.xml')]"/>
                        <xsl:variable name="mentionedObjects" select="//tei:note[@type='mentioned']/tei:ref[@type='cmif:mentionsObject']"/>
                        <xsl:if test="$mentionedPersons or $mentionedPlaces or $mentionedBibl or $mentionedManuscripts or $mentionedObjects">
                            <section id="mentioned" class="mb-4">
                                <h2 class="h5">Mentioned in this letter</h2>
                                <xsl:if test="$mentionedPersons">
                                    <h3 class="h6 mt-3">Persons</h3>
                                    <ul class="list-unstyled small mb-2">
                                        <xsl:for-each select="$mentionedPersons">
                                            <li>
                                                <a href="../persons.html?q={encode-for-uri(normalize-space(tei:rs))}">
                                                    <xsl:value-of select="normalize-space(tei:rs)"/>
                                                </a>
                                            </li>
                                        </xsl:for-each>
                                    </ul>
                                </xsl:if>
                                <xsl:if test="$mentionedPlaces">
                                    <h3 class="h6 mt-3">Places</h3>
                                    <ul class="list-unstyled small mb-2">
                                        <xsl:for-each select="$mentionedPlaces">
                                            <li>
                                                <a href="../places.html?q={encode-for-uri(normalize-space(tei:rs))}">
                                                    <xsl:value-of select="normalize-space(tei:rs)"/>
                                                </a>
                                            </li>
                                        </xsl:for-each>
                                    </ul>
                                </xsl:if>
                                <xsl:if test="$mentionedManuscripts">
                                    <h3 class="h6 mt-3">Manuscripts</h3>
                                    <ul class="list-unstyled small mb-2">
                                        <xsl:for-each select="$mentionedManuscripts">
                                            <xsl:variable name="msId" select="substring-after(@target, '#')"/>
                                            <xsl:variable name="ms" select="document('../../../data/register/lassberg-manuscripts.xml')//tei:msDesc[@xml:id = $msId]"/>
                                            <xsl:variable name="msName" select="if (normalize-space($ms/tei:msIdentifier/tei:msName) != '') then normalize-space($ms/tei:msIdentifier/tei:msName) else normalize-space(tei:rs)"/>
                                            <xsl:variable name="where" select="string-join(($ms/tei:msIdentifier/tei:settlement, $ms/tei:msIdentifier/tei:repository, $ms/tei:msIdentifier/tei:idno[@type = 'shelfmark'])[normalize-space(.) != ''], ', ')"/>
                                            <xsl:variable name="hspId" select="normalize-space($ms/tei:msIdentifier/tei:altIdentifier[@type = 'hsp']/tei:idno)"/>
                                            <li class="mb-1">
                                                <a href="../manuscripts.html?q={encode-for-uri($msName)}"><xsl:value-of select="$msName"/></a>
                                                <xsl:if test="$where != ''"><span class="text-muted"> (<xsl:value-of select="$where"/>)</span></xsl:if>
                                                <xsl:if test="$hspId != ''">
                                                    <xsl:text> </xsl:text>
                                                    <a href="https://handschriftenportal.de/search?hspobjectid={$hspId}" target="_blank" rel="noopener noreferrer">(HSP)</a>
                                                </xsl:if>
                                            </li>
                                        </xsl:for-each>
                                    </ul>
                                </xsl:if>
                                <xsl:if test="$mentionedObjects">
                                    <h3 class="h6 mt-3">Objects</h3>
                                    <ul class="list-unstyled small mb-2">
                                        <xsl:for-each select="$mentionedObjects">
                                            <xsl:variable name="obj" select="document('../../../data/register/lassberg-objects.xml')//tei:object[@xml:id = substring-after(current()/@target, '#')]"/>
                                            <xsl:variable name="held" select="normalize-space($obj/tei:objectIdentifier/tei:idno[@type = 'inventory'])"/>
                                            <xsl:variable name="wd" select="normalize-space($obj/tei:objectIdentifier/tei:idno[@type = 'wikidata'])"/>
                                            <li class="mb-1">
                                                <xsl:variable name="objName" select="if ($obj) then normalize-space($obj/tei:objectIdentifier/tei:objectName) else normalize-space(tei:rs)"/>
                                                <a lang="de" href="../objects.html?q={encode-for-uri($objName)}" title="{normalize-space($obj/tei:desc)}">
                                                    <xsl:value-of select="$objName"/>
                                                </a>
                                                <xsl:if test="$held != ''"><span class="text-muted"> (<xsl:value-of select="$held"/>)</span></xsl:if>
                                                <xsl:if test="$wd != ''">
                                                    <xsl:text> </xsl:text>
                                                    <a href="{$wd}" target="_blank" rel="noopener noreferrer">(Wikidata)</a>
                                                </xsl:if>
                                            </li>
                                        </xsl:for-each>
                                    </ul>
                                </xsl:if>
                                <xsl:if test="$mentionedBibl">
                                    <h3 class="h6 mt-3">Literature</h3>
                                    <ul class="list-unstyled small mb-0">
                                        <xsl:for-each select="$mentionedBibl">
                                            <li class="mb-1">
                                                <a href="../literature.html?q={encode-for-uri(normalize-space(tei:rs))}">
                                                    <xsl:value-of select="normalize-space(tei:rs)"/>
                                                </a>
                                                <xsl:text> </xsl:text>
                                                <a href="../explore.html?node={substring-after(@target, '#')}"
                                                    title="Show in the knowledge graph" class="small">graph</a>
                                            </li>
                                        </xsl:for-each>
                                    </ul>
                                </xsl:if>
                            </section>
                        </xsl:if>

                        </aside>
                        </div>

                        <!-- Main column: the letter text(s) -->
                        <div class="col-lg-8 order-lg-1">
                        <!-- Original Text Section -->
                        <xsl:variable name="transcriptionDiv"
                            select="(tei:text//tei:div[@type = 'original'] | tei:text//tei:div[@type = 'print'])[1]"/>
                        <section id="original-text" class="mb-4">
                            <h2>Original Text
                                <xsl:choose>
                                    <xsl:when test="$transcriptionDiv/@type = 'print'">
                                        <span class="transcription-source badge-print"
                                            title="Text captured by OCR from the printed edition, see Printed in under Metadata">Transcribed from the printed edition (OCR)</span>
                                    </xsl:when>
                                    <xsl:when test="$transcriptionDiv/@type = 'original' and contains($transcriptionDiv/@resp, '#gemini')">
                                        <span class="transcription-source badge-machine"
                                            title="Automatically produced text (Kraken + Gemini), not checked against the scan">Machine transcription from the manuscript (Kraken + Gemini), unchecked</span>
                                    </xsl:when>
                                    <xsl:when test="$transcriptionDiv/@type = 'original'">
                                        <span class="transcription-source badge-manuscript"
                                            title="Diplomatic transcription of the manuscript">Transcribed from the manuscript (Transkribus)</span>
                                    </xsl:when>
                                    <xsl:otherwise/>
                                </xsl:choose>
                            </h2>
                            <!-- Review provenance (docs/TEI.md "Letter status model"): show when
                                 and by whom the encoding was reviewed, if it has been. -->
                            <xsl:variable name="reviewEntry"
                                select="(/tei:TEI/tei:teiHeader/tei:revisionDesc//tei:change[@status = 'reviewed'])[last()]"/>
                            <xsl:if test="$reviewEntry">
                                <p class="text-muted small mb-2">
                                    <xsl:text>Encoding reviewed </xsl:text>
                                    <xsl:value-of select="$reviewEntry/@when"/>
                                    <xsl:if test="$reviewEntry/@who">
                                        <xsl:text> (</xsl:text>
                                        <xsl:value-of select="translate($reviewEntry/@who, '#', '')"/>
                                        <xsl:text>)</xsl:text>
                                    </xsl:if>
                                </p>
                            </xsl:if>
                            <!-- Line-accurate vs. running-text toggle: only meaningful for
                                 manuscript transcriptions that actually carry <lb> (Transkribus
                                 line data) — print/OCR divs never have <lb>, see docs/TEI.md "Die
                                 vier <div>-Fassungen". Both renderings are pre-built at compile
                                 time (mode="flowing" suppresses <lb>'s line break instead of
                                 emitting one, see the tei:lb templates below); a tiny inline
                                 script toggles which one is visible, so no client-side XSLT/JS
                                 re-rendering is needed. -->
                            <xsl:choose>
                                <xsl:when test="$transcriptionDiv//tei:lb">
                                    <div class="btn-group btn-group-sm mb-2" role="group"
                                        aria-label="Text view">
                                        <button type="button" id="view-lines-btn"
                                            class="btn btn-outline-secondary active"
                                            onclick="document.getElementById('view-lines').classList.remove('d-none'); document.getElementById('view-flow').classList.add('d-none'); this.classList.add('active'); document.getElementById('view-flow-btn').classList.remove('active');">Line by line</button>
                                        <button type="button" id="view-flow-btn"
                                            class="btn btn-outline-secondary"
                                            onclick="document.getElementById('view-flow').classList.remove('d-none'); document.getElementById('view-lines').classList.add('d-none'); this.classList.add('active'); document.getElementById('view-lines-btn').classList.remove('active');">Continuous text</button>
                                    </div>
                                    <div id="view-lines">
                                        <xsl:apply-templates select="$transcriptionDiv"/>
                                    </div>
                                    <div id="view-flow" class="d-none">
                                        <xsl:apply-templates select="$transcriptionDiv" mode="flowing"/>
                                    </div>
                                </xsl:when>
                                <xsl:otherwise>
                                    <div>
                                        <xsl:apply-templates select="$transcriptionDiv"/>
                                    </div>
                                </xsl:otherwise>
                            </xsl:choose>



                            <xsl:variable name="doc-id" select="/tei:TEI/@xml:id"/>
                                <xsl:choose>

                                    <xsl:when test="document('../../../data/register/lassberg-letters.xml')//tei:correspDesc[@key = $doc-id]/tei:note[@type='iiif_manifest']">
                                        <div class="mirador-parent">
                                            <div id="mirador-viewer"></div>
                                        </div>                                    </xsl:when>
                                    <xsl:otherwise></xsl:otherwise> <!-- Default value -->
                                </xsl:choose>
                            
                        
                        </section>
                        
                                  
                        
                        <xsl:if test="tei:text//tei:div[@type = 'normalized']">
                            <details id="normalised-text" class="text-version mb-4">
                                <summary>Normalized text</summary>
                                <div>
                                    <xsl:apply-templates
                                        select="tei:text//tei:div[@type = 'normalized']"/>
                                </div>
                            </details>
                        </xsl:if>
                        <!-- Translation Section -->
                        <xsl:if test="tei:text//tei:div[@type = 'translation']">
                            <details id="translation" class="text-version mb-4">
                                <summary>Translation</summary>
                                <div>
                                    <xsl:apply-templates
                                        select="tei:text//tei:div[@type = 'translation']"/>
                                </div>
                            </details>
                        </xsl:if>
                        <!-- Related letters (filled client-side by js/related.js from the
                             precomputed embedding+graph suggestions in json/explore/related.json) -->
                        <div id="related-letters"/>
                        </div>
                        </div>
                    </div>
                </main>

                <xsl:call-template name="site-footer">
                    <xsl:with-param name="base" select="'../../'"/>
                </xsl:call-template>

                <!-- Related-letters block (neuro-symbolic suggestions, precomputed) -->
                <script src="../../js/related.js"/>
                <!-- Leaflet JS from CDN -->
                <script src="https://unpkg.com/leaflet/dist/leaflet.js"/>
                <!-- Initialize the Leaflet map. Every marker is emitted only when its register
                     entry actually has coordinates (the old version emitted setView([], 7) for
                     letters whose place lacked coords or sat under correspAction[received] - the
                     known place-under-received quirk - which crashed the whole script and left
                     an empty map). No coordinates at all -> the map section is hidden. -->
                <script>
                    <!-- Departure place: docs/TEI.md defines placeName as the departure place
                         regardless of which correspAction wraps it, so fall back to received. -->
                    <xsl:variable name="sentPlaceName"
                        select="(//tei:correspAction[@type = 'sent']/tei:placeName,
                                 //tei:correspAction[@type = 'received']/tei:placeName)[1]"/>
                    <xsl:variable name="sentPlace" select="substring-after($sentPlaceName/@key, '#')"/>
                    <xsl:variable name="sentPlaceCoord" select="normalize-space(document('../../../data/register/lassberg-places.xml')//tei:place[@xml:id = $sentPlace]/tei:location/tei:geo/text())"/>

                    <!-- Some register entries hold a "-" placeholder in <geo> (coordinates
                         unknown) - only a real "lat, lon" pair may be emitted into the JS. -->
                    <xsl:variable name="coordPattern" select="'^-?[0-9]+(\.[0-9]+)?\s*,\s*-?[0-9]+(\.[0-9]+)?$'"/>
                    var letterPlaces = [];
                    <xsl:if test="matches($sentPlaceCoord, $coordPattern)">
                    letterPlaces.push({ coords: [<xsl:value-of select="$sentPlaceCoord"/>], label: "<xsl:value-of select="normalize-space($sentPlaceName)"/>", kind: "sent" });
                    </xsl:if>
                    <xsl:for-each select="//tei:ref[@type = 'cmif:mentionsPlace']">
                        <xsl:variable name="mentionedPlace" select="substring-after(./@target, '#')"/>
                        <xsl:variable name="mentionedPlaceCoord" select="normalize-space(document('../../../data/register/lassberg-places.xml')//tei:place[@xml:id = $mentionedPlace]/tei:location/tei:geo/text())"/>
                        <xsl:if test="matches($mentionedPlaceCoord, $coordPattern) and $mentionedPlace != $sentPlace">
                    letterPlaces.push({ coords: [<xsl:value-of select="$mentionedPlaceCoord"/>], label: "<xsl:value-of select="normalize-space(./tei:rs)"/>", kind: "mentioned" });
                        </xsl:if>
                    </xsl:for-each>

                    if (letterPlaces.length === 0) {
                        document.getElementById('map').style.display = 'none';
                    } else {
                        var map = L.map('mapid', { scrollWheelZoom: false });
                        // OpenStreetMap standard tiles (CARTO basemaps now require an API key).
                        L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', {
                            attribution: '&amp;copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors',
                            maxZoom: 19
                        }).addTo(map);

                        var bounds = [];
                        letterPlaces.forEach(function (p) {
                            var isSent = p.kind === 'sent';
                            var marker = L.circleMarker(p.coords, isSent
                                ? { radius: 8, color: '#7c2d16', weight: 2, fillColor: '#a03e22', fillOpacity: 0.85 }
                                : { radius: 6, color: '#8a3a91', weight: 1.5, fillColor: '#b57cc0', fillOpacity: 0.75 }
                            ).addTo(map).bindPopup((isSent ? 'Sent from: ' : 'Mentioned: ') + p.label);
                            bounds.push(p.coords);
                        });
                        if (bounds.length > 1) {
                            map.fitBounds(bounds, { padding: [25, 25], maxZoom: 9 });
                        } else {
                            map.setView(bounds[0], 8);
                        }
                    }
                </script>
                <!-- Bootstrap 5 JS Bundle (includes Popper) -->
                <script>
                    // Initialize all tooltips
                    var tooltipTriggerList = [].slice.call(document.querySelectorAll('[data-bs-toggle="tooltip"]'))
                    tooltipTriggerList.forEach(function (tooltipTriggerEl) {
                    new bootstrap.Tooltip(tooltipTriggerEl)
                    })
                </script>
                
                <xsl:variable name="doc-id" select="/tei:TEI/@xml:id"/>
                <xsl:variable name="iiif-manifest" 
                    select="document('../../../data/register/lassberg-letters.xml')//tei:correspDesc[@key = $doc-id]//tei:note[@type='iiif_manifest']/text()"/>
                
                
                
                <xsl:variable name="iiif-canvas">
                    <xsl:choose>
                        <xsl:when test="document('../../../data/register/lassberg-letters.xml')//tei:correspDesc[@key = $doc-id]/tei:note[@type='iiif_canvas']">
                            <xsl:text>canvasId: "</xsl:text><xsl:value-of select="normalize-space(document('../../../data/register/lassberg-letters.xml')//tei:correspDesc[@key = $doc-id]/tei:note[@type='iiif_canvas'])"/><xsl:text>",</xsl:text>
                        </xsl:when>
                        <xsl:otherwise></xsl:otherwise> <!-- Default value -->
                    </xsl:choose>
                </xsl:variable>
                <xsl:choose>
                    <xsl:when test="$iiif-manifest">
                <script>
                    document.addEventListener('DOMContentLoaded', function () {
                    Mirador.viewer({
                    id: "mirador-viewer", // The ID of the div where Mirador will be initialized
                    windows: [
                    {
                    manifestId: "<xsl:value-of select='$iiif-manifest'/>", // Replace with your IIIF manifest file path
                    <xsl:value-of select='$iiif-canvas'/> // Opens the first canvas by default
                    viewType: "single", // Ensures single-page view mode
                    defaultView: "single"}
                    ]
                    });
                    });
                </script>
                    </xsl:when>
                    <xsl:otherwise></xsl:otherwise>
                </xsl:choose>
                
                
            </body>
        </html>
    </xsl:template>

    <!-- Templates for the epistolary-formula elements introduced 2026-07-10 (docs/TEI.md,
         "opener/closer/dateline/salute/signed/address"). Without these, XSLT's built-in default
         template applies to their children with no HTML wrapper, so text from a <p>, an
         <opener>, and a <closer> would all run together with no block separation.
         mode="#default flowing" so these also apply under mode="flowing" (the running-text view toggle,
         see the tei:lb templates below) — without it, Saxon's built-in rules would take over in
         that mode and strip all these wrappers/tooltips instead of reusing them. -->
    <xsl:template match="tei:p">
        <p><xsl:apply-templates mode="#current"/></p>
    </xsl:template>

    <xsl:template match="tei:opener" mode="#default flowing">
        <div class="letter-opener"><xsl:apply-templates mode="#current"/></div>
    </xsl:template>

    <xsl:template match="tei:closer" mode="#default flowing">
        <div class="letter-closer"><xsl:apply-templates mode="#current"/></div>
    </xsl:template>

    <xsl:template match="tei:address" mode="#default flowing">
        <p class="letter-address"><xsl:apply-templates mode="#current"/></p>
    </xsl:template>

    <xsl:template match="tei:dateline" mode="#default flowing">
        <p class="letter-dateline"><xsl:apply-templates mode="#current"/></p>
    </xsl:template>

    <xsl:template match="tei:salute" mode="#default flowing">
        <p class="letter-salute"><xsl:apply-templates mode="#current"/></p>
    </xsl:template>

    <xsl:template match="tei:signed" mode="#default flowing">
        <p class="letter-signed"><xsl:apply-templates mode="#current"/></p>
    </xsl:template>

    <xsl:template match="tei:postscript">
        <div class="letter-postscript"><xsl:apply-templates mode="#current"/></div>
    </xsl:template>

    <xsl:template match="tei:postscript" mode="flowing">
        <div class="letter-postscript"><xsl:call-template name="flow-blocks"/></div>
    </xsl:template>

    <!-- Archival apparatus (docs/TEI.md, "Archivalische Apparate") — never the letter's own
         voice, kept visually distinct via CSS rather than blended into opener/closer/p. -->
    <xsl:template match="tei:fw" mode="#default flowing">
        <div class="letter-fw"><xsl:apply-templates mode="#current"/></div>
    </xsl:template>

    <!-- Catchword (Kustode): inline and muted, not a block inside the paragraph (docs/TEI.md
         "Kustoden und Streichungen"). -->
    <xsl:template match="tei:fw[@type = 'catch']" mode="#default flowing">
        <span class="letter-fw-catch" title="Kustode"><xsl:apply-templates mode="#current"/></span>
    </xsl:template>

    <!-- Struck-through but legible text in the source. -->
    <xsl:template match="tei:del" mode="#default flowing">
        <del class="letter-del" title="struck through in the original"><xsl:apply-templates mode="#current"/></del>
    </xsl:template>

    <!-- Editorial comment inside the transcription (docs/TEI.md "Kommentare im Brieftext"):
         rendered as a marker with the comment as tooltip, never as running text. -->
    <xsl:template match="tei:note[@type = 'commentary']" mode="#default flowing" name="commentary-marker">
        <sup class="letter-commentary" data-bs-toggle="tooltip" data-bs-placement="auto" title="{normalize-space(.)}">[Anm.]</sup>
    </xsl:template>

    <!-- A comment on a block of verse stands behind the block in the file. Its marker is set at
         the end of the last verse (see the tei:l templates), not on a line of its own. -->
    <xsl:template match="tei:note[@type = 'commentary'][preceding-sibling::node()[not(self::text()[not(normalize-space())])][1][self::tei:lg or self::tei:quote[tei:lg]]]"
        mode="#default flowing" priority="2"/>

    <xsl:template name="verse-comment">
        <xsl:variable name="block" select="(ancestor::tei:quote[tei:lg], ancestor::tei:lg[last()])[1]"/>
        <xsl:if test=". is ($block//tei:l)[last()]">
            <xsl:for-each select="$block/following-sibling::node()[not(self::text()[not(normalize-space())])][1][self::tei:note[@type = 'commentary']]">
                <xsl:call-template name="commentary-marker"/>
            </xsl:for-each>
        </xsl:if>
    </xsl:template>

    <!-- A possible slip of the writer: the text shows what the letter says (sic). The proposed
         correction (corr) is not shown in the text and is explained in a commentary note. -->
    <xsl:template match="tei:choice[tei:sic]/tei:corr" mode="#default flowing"/>

    <!-- An addition in the margin or without a stated place is set off as a block. It is a
         span, because it can stand inside a paragraph. An addition above or below the line
         stays in the running text. -->
    <xsl:template match="tei:add" mode="#default flowing">
        <span class="letter-add" title="added{if (@place) then concat(' (', @place, ')') else ''}"><xsl:apply-templates mode="#current"/></span>
    </xsl:template>

    <xsl:template match="tei:add[@place = ('above', 'below', 'inline')]" mode="#default flowing">
        <span class="letter-add-inline" title="added {@place} the line"><xsl:apply-templates mode="#current"/></span>
    </xsl:template>

    <!-- Uncertain reading, text supplied by the editor, text lost -->
    <xsl:template match="tei:unclear" mode="#default flowing">
        <span class="letter-unclear" title="uncertain reading"><xsl:apply-templates mode="#current"/></span>
    </xsl:template>

    <xsl:template match="tei:supplied" mode="#default flowing">
        <span class="letter-supplied" title="lost in the original, supplied by the editor">[<xsl:apply-templates mode="#current"/>]</span>
    </xsl:template>

    <xsl:template match="tei:gap[@reason = ('damage', 'illegible')]" mode="#default flowing">
        <span class="letter-gap" title="{if (@reason = 'damage') then 'text lost through damage' else 'illegible'}">[…]</span>
    </xsl:template>

    <!-- Passages in another language (docs/TEI.md "Fremdsprachige Stellen und Zitate") -->
    <xsl:template match="tei:foreign" mode="#default flowing">
        <span class="letter-foreign" lang="{@xml:lang}" title="{f:lang-name(@xml:lang)}"><xsl:apply-templates mode="#current"/></span>
    </xsl:template>

    <xsl:template match="tei:quote" mode="#default flowing">
        <span class="letter-quote{if (@xml:lang) then ' letter-foreign' else ''}{if (tei:lg) then ' letter-quote-verse' else ''}">
            <xsl:if test="@xml:lang">
                <xsl:attribute name="lang" select="@xml:lang"/>
                <xsl:attribute name="title" select="concat('Quotation, ', f:lang-name(@xml:lang))"/>
            </xsl:if>
            <xsl:apply-templates mode="#current"/>
        </span>
    </xsl:template>

    <!-- Verse (docs/TEI.md "Verse und Gedichte"). The line view keeps the lines of the
         manuscript: a group of verses is a block, and the line breaks come from lb. The reading
         view sets one verse per line, the number of a poem above its first stanza and the
         number of a stanza in front of it. All elements are spans, because verse can stand
         inside a paragraph. -->
    <xsl:template match="tei:lg">
        <span class="letter-lg{if (@type) then concat(' letter-lg-', @type) else ''}">
            <xsl:if test="@xml:lang"><xsl:attribute name="lang" select="@xml:lang"/></xsl:if>
            <xsl:apply-templates mode="#current"/>
        </span>
    </xsl:template>

    <xsl:template match="tei:lg" mode="flowing">
        <span class="letter-lg letter-lg-reading{if (@type) then concat(' letter-lg-', @type) else ''}">
            <xsl:if test="@xml:lang"><xsl:attribute name="lang" select="@xml:lang"/></xsl:if>
            <xsl:apply-templates mode="#current"/>
        </span>
    </xsl:template>

    <xsl:template match="tei:l">
        <span class="letter-l"><xsl:apply-templates mode="#current"/><xsl:call-template name="verse-comment"/></span>
    </xsl:template>

    <xsl:template match="tei:l" mode="flowing">
        <span class="letter-l letter-l-reading"><xsl:apply-templates mode="#current"/><xsl:call-template name="verse-comment"/></span>
    </xsl:template>

    <xsl:template match="tei:lg/tei:label" mode="#default flowing">
        <span class="{if (following-sibling::tei:label) then 'letter-poem-no' else 'letter-stanza-no'}"><xsl:apply-templates mode="#current"/></span>
    </xsl:template>

    <!-- ============================================================================
         LINE BREAKS, PAGE BREAKS AND THE READING VIEW
         The default mode renders the line-by-line view, mode="flowing" the reading view
         ("Continuous text"). The reading view
           - joins words that the manuscript divides at a line end ("Unglük=" + "lichen"),
           - runs a paragraph on across a page break when the sentence continues,
           - shows a page break as a small inline marker instead of a block,
           - removes blanks before punctuation.
         ============================================================================ -->

    <!-- Signs that divide a word at a line end -->
    <!-- (the recognition often sets a blank before the double hyphen: "da =") -->
    <xsl:variable name="hyphenAtEnd" select="'( ?[=⸗¬]|-)\s*$'"/>

    <!-- The next "leaf" after a node in document order: text with content, lb, pb or gap -->
    <xsl:function name="f:next-leaf" as="node()?">
        <xsl:param name="n" as="node()"/>
        <xsl:sequence select="$n/following::node()[self::text()[normalize-space()] or self::tei:lb or self::tei:pb or self::tei:gap][1]"/>
    </xsl:function>

    <!-- The lb and pb elements that follow a node directly, and after them the leaf that ends
         this run (usually the first text of the next line) -->
    <xsl:function name="f:chain" as="node()*">
        <xsl:param name="n" as="node()"/>
        <xsl:variable name="x" select="f:next-leaf($n)"/>
        <xsl:sequence select="if ($x[self::tei:lb or self::tei:pb]) then ($x, f:chain($x)) else $x"/>
    </xsl:function>

    <!-- Text of apparatus elements never takes part in joining words -->
    <xsl:function name="f:apparatus" as="xs:boolean">
        <xsl:param name="t" as="node()"/>
        <xsl:sequence select="exists($t/ancestor::tei:fw | $t/ancestor::tei:note | $t/ancestor::tei:add)"/>
    </xsl:function>

    <!-- How a text node ends at a line break:
         'join'     the word continues in lower case on the next line, the sign is dropped
         'compound' the next line starts with a capital ("Donau=" + "Eschingen"), a hyphen stays
         ''         no divided word. "Ein- und Ausgang" keeps its hyphen and its blank. -->
    <xsl:function name="f:break-kind" as="xs:string">
        <xsl:param name="t" as="node()"/>
        <xsl:choose>
            <xsl:when test="not($t/self::text()) or f:apparatus($t) or exists($t/ancestor::tei:l) or not(matches($t, concat('\p{L}', $hyphenAtEnd)))">
                <xsl:sequence select="''"/>
            </xsl:when>
            <xsl:otherwise>
                <xsl:variable name="chain" select="f:chain($t)"/>
                <xsl:variable name="next" select="$chain[last()]"/>
                <xsl:sequence select="
                    if (empty($chain[self::tei:lb]) or not($next/self::text()) or f:apparatus($next)) then ''
                    else if (matches($next, '^\s*(und|oder|bis|u\.)\s')) then ''
                    else if (matches($next, '^\s*[=⸗]?\p{Ll}')) then 'join'
                    else if (matches($next, '^\s*[=⸗]?\p{Lu}')) then 'compound'
                    else ''"/>
            </xsl:otherwise>
        </xsl:choose>
    </xsl:function>

    <!-- The text before a node whose divided word this node continues or interrupts: the last
         text before $n if it ends in a divided word and its run of lb/pb reaches up to $n -->
    <xsl:function name="f:open-word" as="text()?">
        <xsl:param name="n" as="node()"/>
        <xsl:variable name="prev" select="$n/preceding::text()[normalize-space()][1]"/>
        <xsl:sequence select="$prev[f:break-kind(.) != ''][f:chain(.)[last()] is $n or f:chain(.)[last()] &gt;&gt; $n]"/>
    </xsl:function>

    <!-- Blanks before punctuation, which the text recognition produces on some pages -->
    <xsl:function name="f:punct" as="xs:string">
        <xsl:param name="s" as="xs:string"/>
        <xsl:sequence select="replace($s, '([\p{L}\p{N}\)])[ \t]+([,;:!?.])(\s|$)', '$1$2$3')"/>
    </xsl:function>

    <!-- A paragraph that only exists because a new page starts: it begins with a pb (or follows
         one), and the paragraph before it does not end with the end of a sentence -->
    <xsl:function name="f:continues" as="xs:boolean">
        <xsl:param name="p" as="element()"/>
        <xsl:variable name="before" select="$p/preceding-sibling::*[not(self::tei:pb)][1]"/>
        <xsl:variable name="startsPage"
            select="exists($p/node()[not(self::text()[not(normalize-space())])][1][self::tei:pb]) or exists($p/preceding-sibling::*[1][self::tei:pb])"/>
        <xsl:variable name="lastText"
            select="($before//text()[normalize-space()][not(f:apparatus(.))])[last()]"/>
        <xsl:sequence select="exists($p/self::tei:p) and $startsPage and exists($before/self::tei:p) and exists($lastText)
            and not(matches($lastText, '[.!?][&quot;“”»«)\]]*\s*$'))"/>
    </xsl:function>

    <!-- Line view: one line of the manuscript per line. No empty line at the start of a
         paragraph or after a page marker. -->
    <xsl:template match="tei:lb">
        <xsl:if test="preceding-sibling::node()[not(self::text()[not(normalize-space())])][1][not(self::tei:pb)]">
            <br/>
        </xsl:if>
    </xsl:template>

    <!-- Inside verse the block of the lg already starts a new line: only a line break that has
         text before it in the same group of verses is shown. -->
    <xsl:template match="tei:lg//tei:lb" priority="1">
        <xsl:variable name="lg" select="ancestor::tei:lg[1]"/>
        <xsl:if test="exists(preceding::text()[normalize-space()][ancestor::tei:lg[1] is $lg])">
            <br/>
        </xsl:if>
    </xsl:template>

    <xsl:template match="tei:lb" mode="flowing"/>

    <!-- Line view: a page break is a rule with the page number -->
    <xsl:template match="tei:pb">
        <span class="letter-pb" id="page-{@n}">
            <span class="letter-pb-label">Page <xsl:value-of select="@n"/></span>
        </span>
    </xsl:template>

    <!-- Reading view: a page break is a small marker in the running text. The first page gets
         none. Inside a divided word the marker is moved behind the word (see text() below). -->
    <xsl:template match="tei:pb" mode="flowing" name="pb-inline">
        <xsl:param name="force" select="false()"/>
        <xsl:variable name="isFirst" select="empty(preceding::text()[normalize-space()][ancestor::tei:div[1] is current()/ancestor::tei:div[1]])"/>
        <xsl:if test="$force or not($isFirst or exists(f:open-word(.)))">
            <xsl:text> </xsl:text>
            <span class="letter-pb-inline" title="Page {@n} begins here">|<xsl:value-of select="@n"/>|</span>
            <xsl:text> </xsl:text>
        </xsl:if>
    </xsl:template>

    <!-- <lb break="no"/> stands inside a word ("un" | "möglich"). The files often keep a blank
         before the element, which must not separate the two halves in the reading view. -->
    <xsl:function name="f:before-nobreak" as="xs:boolean">
        <xsl:param name="t" as="node()"/>
        <xsl:sequence select="exists($t/following::node()[not(self::text()[not(normalize-space())])][1][self::tei:lb[@break = 'no']])"/>
    </xsl:function>
    <xsl:function name="f:after-nobreak" as="xs:boolean">
        <xsl:param name="t" as="node()"/>
        <xsl:sequence select="exists($t/preceding::node()[not(self::text()[not(normalize-space())])][1][self::tei:lb[@break = 'no']])"/>
    </xsl:function>

    <xsl:template match="text()" mode="flowing">
        <xsl:variable name="kind" select="f:break-kind(.)"/>
        <xsl:variable name="open" select="f:open-word(.)"/>
        <xsl:variable name="t0" select="
            if (f:before-nobreak(.) and f:after-nobreak(.)) then replace(., '^\s+|\s+$', '')
            else if (f:before-nobreak(.)) then replace(., '\s+$', '')
            else if (f:after-nobreak(.)) then replace(., '^\s+', '')
            else string(.)"/>
        <xsl:choose>
            <!-- white space between the two halves of a divided word -->
            <xsl:when test="not(normalize-space()) and (exists($open) or f:before-nobreak(.) or f:after-nobreak(.))"/>
            <xsl:when test="not(normalize-space())"><xsl:value-of select="."/></xsl:when>
            <xsl:otherwise>
                <xsl:variable name="s1" select="
                    if ($kind = 'join') then replace($t0, $hyphenAtEnd, '')
                    else if ($kind = 'compound') then replace($t0, $hyphenAtEnd, '-')
                    else $t0"/>
                <!-- the second half of a divided word: no blank, and no repeated sign at the line start -->
                <xsl:variable name="s2" select="if (exists($open)) then replace(replace($s1, '^\s+', ''), '^[=⸗]', '') else $s1"/>
                <!-- a blank before punctuation that follows an inline element such as a name -->
                <xsl:variable name="s3" select="
                    if (preceding-sibling::node()[1][self::*][not(self::tei:lb or self::tei:pb)])
                    then replace($s2, '^[ \t]+([,;:!?.])(\s|$)', '$1$2') else $s2"/>
                <!-- the double hyphen of the manuscript is never shown in the reading view: where a
                     word is not joined ("Welfen= und", "Donau=Eschingen") it becomes a hyphen -->
                <xsl:variable name="s" select="
                    replace(replace(replace(f:punct($s3),
                        '(\p{L}) ?[=⸗¬] (und|oder|bis|u\.) ', '$1- $2 '),
                        '(\p{L}) ?[=⸗¬] ?(\p{L})', '$1-$2'),
                        '(\p{L}) ?[=⸗¬]', '$1-')"/>
                <xsl:variable name="pages" select="if (exists($open)) then f:chain($open)[self::tei:pb] else ()"/>
                <xsl:choose>
                    <xsl:when test="exists($pages)">
                        <!-- the rest of the divided word first, then the page marker -->
                        <xsl:variable name="word" select="(tokenize($s, '\s+')[. != ''])[1]"/>
                        <xsl:value-of select="$word"/>
                        <xsl:for-each select="$pages">
                            <xsl:call-template name="pb-inline">
                                <xsl:with-param name="force" select="true()"/>
                            </xsl:call-template>
                        </xsl:for-each>
                        <xsl:value-of select="replace(substring-after($s, $word), '^\s+', '')"/>
                    </xsl:when>
                    <xsl:otherwise><xsl:value-of select="$s"/></xsl:otherwise>
                </xsl:choose>
            </xsl:otherwise>
        </xsl:choose>
    </xsl:template>

    <!-- Line view of a machine transcription: blanks before punctuation are an artefact of the
         text recognition and are removed. Checked transcriptions are shown as they are. -->
    <xsl:template match="tei:div[contains(@resp, '#gemini')]//text()[normalize-space()]">
        <xsl:value-of select="f:punct(.)"/>
    </xsl:template>

    <!-- Reading view: the blocks of the transcription. Paragraphs that only continue a sentence
         on a new page are merged into the paragraph before them. -->
    <xsl:template match="tei:div[@type = ('original', 'print')]" mode="flowing">
        <xsl:call-template name="flow-blocks"/>
    </xsl:template>

    <xsl:template name="flow-blocks">
        <xsl:for-each-group select="*"
            group-starting-with="*[not(f:continues(.))][not(self::tei:pb and following-sibling::*[1][f:continues(.)] and preceding-sibling::*[1][self::tei:p])]">
            <xsl:choose>
                <xsl:when test="self::tei:p">
                    <p>
                        <xsl:for-each select="current-group()">
                            <xsl:choose>
                                <xsl:when test="self::tei:p">
                                    <xsl:variable name="lastBefore"
                                        select="(preceding-sibling::tei:p[1]//text()[normalize-space()])[last()]"/>
                                    <xsl:if test="position() &gt; 1 and not(f:break-kind($lastBefore) != '')">
                                        <xsl:text> </xsl:text>
                                    </xsl:if>
                                    <xsl:apply-templates mode="flowing"/>
                                </xsl:when>
                                <xsl:otherwise><xsl:apply-templates select="." mode="flowing"/></xsl:otherwise>
                            </xsl:choose>
                        </xsl:for-each>
                    </p>
                </xsl:when>
                <xsl:otherwise>
                    <xsl:apply-templates select="current-group()" mode="flowing"/>
                </xsl:otherwise>
            </xsl:choose>
        </xsl:for-each-group>
    </xsl:template>

    <!-- A manuscript page for which the text recognition returned nothing (machine
         transcriptions, scripts/htr/import_production.py) -->
    <xsl:template match="tei:gap[@reason = 'not-transcribed']" mode="#default flowing">
        <span class="text-muted fst-italic">[Page <xsl:value-of select="preceding-sibling::tei:pb[1]/@n"/> was not captured by the text recognition and is missing]</span>
    </xsl:template>

    <!-- Template for rs elements: using an attribute value template -->
    <xsl:template match="tei:rs" mode="#default flowing">
        <xsl:variable name="rsKey" select="for $k in tokenize(normalize-space(./@key), '\s+') return substring-after($k, '#')"/>
        <xsl:variable name="rsType" select="./@type"/>
        <xsl:variable name="rsKeyText">
            <xsl:choose>
                <!-- Case for Person -->
                <xsl:when test="$rsType = 'person' and exists($rsKey)">
                    <xsl:value-of select="document('../../../data/register/lassberg-persons.xml')//tei:person[@xml:id = $rsKey]/tei:persName[1]/normalize-space()" separator=" / "/>
                </xsl:when>
                
                <!-- Case for Place -->
                <xsl:when test="$rsType = 'place' and exists($rsKey)">
                    <xsl:value-of select="document('../../../data/register/lassberg-places.xml')//tei:place[@xml:id = $rsKey]/tei:placeName/normalize-space(string-join(text(), ''))" separator=" / "/>
                </xsl:when>

                <!-- Object (lassberg-objects.xml) -->
                <xsl:when test="$rsType = 'object' and exists($rsKey)">
                    <xsl:value-of select="document('../../../data/register/lassberg-objects.xml')//tei:object[@xml:id = $rsKey]/tei:objectIdentifier/tei:objectName/normalize-space()" separator=" / "/>
                </xsl:when>

                <!-- Another letter (letter register) -->
                <xsl:when test="$rsType = 'letter' and exists($rsKey)">
                    <xsl:value-of select="for $k in $rsKey return f:letter-label($k)" separator=" / "/>
                </xsl:when>
                <xsl:when test="$rsType = 'letter'">
                    <xsl:text>Letter, not identified or not preserved</xsl:text>
                </xsl:when>
                <xsl:when test="$rsType = ('person', 'place', 'object', 'bibl') and empty($rsKey)">
                    <xsl:value-of select="concat(if ($rsType = 'person') then 'Person' else if ($rsType = 'place') then 'Place' else if ($rsType = 'object') then 'Object' else 'Work', ', not identified')"/>
                </xsl:when>
                
                <!-- Manuscript (msDesc in lassberg-manuscripts.xml): "name – place, library, shelfmark" -->
                <xsl:when test="$rsType = ('witness', 'manuscript') and starts-with($rsKey[1], 'lassberg-witness-')">
                    <xsl:for-each select="document('../../../data/register/lassberg-manuscripts.xml')//tei:msDesc[@xml:id = $rsKey]/tei:msIdentifier">
                        <xsl:variable name="where" select="string-join((tei:settlement, tei:repository, tei:idno[@type = 'shelfmark'])[normalize-space(.) != ''], ', ')"/>
                        <xsl:value-of select="string-join((normalize-space(tei:msName), $where)[normalize-space(.) != ''], ' – ')"/>
                        <xsl:if test="position() != last()"><xsl:text> / </xsl:text></xsl:if>
                    </xsl:for-each>
                </xsl:when>

                <!-- "bibl" (abstract work/edition) and "witness" (specific manuscript/print/charter
                     exemplar, @type="charter" on the <bibl>, see docs/TEI.md "Handschriften- und
                     Druckexemplare, Urkunden") both resolve into lassberg-literature.xml as a
                     <bibl> element with the same title/author/idno shape - only the corpus-facing
                     @type on <rs> differs, not the underlying register structure. -->
                <xsl:when test="$rsType = ('witness', 'manuscript') and empty($rsKey)">
                    <xsl:text>Manuscript, not identified</xsl:text>
                </xsl:when>
                <xsl:when test="$rsType = ('bibl', 'witness', 'manuscript')">
                    <!-- one "author: title." per linked entry, several entries divided by " / " -->
                    <xsl:for-each select="document('../../../data/register/lassberg-literature.xml')//tei:bibl[@xml:id = $rsKey]">
                        <xsl:variable name="authors">
                            <xsl:for-each select="(tei:author | tei:editor)[normalize-space(.) != '']">
                                <xsl:variable name="authorRef" select="substring-after(@key, '#')"/>
                                <xsl:variable name="authorName" select="document('../../../data/register/lassberg-persons.xml')//tei:person[@xml:id = $authorRef]/tei:persName/text()"/>
                                <xsl:value-of select="if (normalize-space(string-join($authorName, '')) != '') then normalize-space(($authorName)[1]) else normalize-space(.)"/>
                                <xsl:if test="self::tei:editor"> (ed.)</xsl:if>
                                <xsl:if test="position() != last()">
                                    <xsl:text>; </xsl:text>
                                </xsl:if>
                            </xsl:for-each>
                        </xsl:variable>
                        <xsl:variable name="title" select="normalize-space(string-join(tei:title, ' '))"/>
                        <xsl:if test="normalize-space($authors) != ''">
                            <xsl:value-of select="normalize-space($authors)"/>
                            <xsl:text>: </xsl:text>
                        </xsl:if>
                        <xsl:value-of select="$title"/>
                        <xsl:if test="not(ends-with($title, '.'))">
                            <xsl:text>.</xsl:text>
                        </xsl:if>
                        <xsl:if test="position() != last()">
                            <xsl:text> / </xsl:text>
                        </xsl:if>
                    </xsl:for-each>
                </xsl:when>



                <!-- Default case if none of the above match -->
                <xsl:otherwise>
                    <xsl:text>Unknown</xsl:text>
                </xsl:otherwise>
            </xsl:choose>
        </xsl:variable>
        
      
            
        <span class="rs-{@type}" data-bs-toggle="tooltip"
            data-bs-html="true"
            data-bs-placement="auto"
            title="&lt;strong&gt;{$rsKeyText}&lt;/strong&gt;">
            <xsl:apply-templates mode="#current"/>
            <xsl:variable name="rsKey" select="for $k in tokenize(normalize-space(./@key), '\s+') return substring-after($k, '#')"/>
            <xsl:variable name="rsType" select="./@type"/>
            <xsl:choose>
                <!-- Case for Person -->
                <xsl:when test="$rsType = 'person'">
                    <xsl:for-each select="document('../../../data/register/lassberg-persons.xml')//tei:person[@xml:id = $rsKey][normalize-space(@ref) != '']"><a href="{@ref}"><img src="https://upload.wikimedia.org/wikipedia/commons/8/8e/Logo_Gemeinsame_Normdatei_%28GND%29.svg" alt="GND Icon" height="12"/></a></xsl:for-each>
                </xsl:when>
                
                <!-- Case for Place -->
                <xsl:when test="$rsType = 'place'">
                    <xsl:for-each select="document('../../../data/register/lassberg-places.xml')//tei:place[@xml:id = $rsKey]/tei:placeName[normalize-space(@ref) != '']"><a href="{@ref}"><img src="https://upload.wikimedia.org/wikipedia/commons/f/ff/Wikidata-logo.svg" alt="WIKIDATA Icon" height="12"/></a></xsl:for-each>
                </xsl:when>

                <!-- Another letter: link to its page, if the edition has its text -->
                <xsl:when test="$rsType = 'letter'">
                    <xsl:for-each select="$rsKey[f:has-page(.)]">
                        <a class="rs-letter-link" href="{.}.html" title="Open this letter">↗</a>
                    </xsl:for-each>
                </xsl:when>

                <!-- Object: link to Wikidata, if the register has one -->
                <xsl:when test="$rsType = 'object'">
                    <xsl:for-each select="document('../../../data/register/lassberg-objects.xml')//tei:object[@xml:id = $rsKey]/tei:objectIdentifier/tei:idno[@type = 'wikidata']">
                        <a href="{normalize-space(.)}" target="_blank" rel="noopener noreferrer"><img src="https://upload.wikimedia.org/wikipedia/commons/f/ff/Wikidata-logo.svg" alt="WIKIDATA Icon" height="12"/></a>
                    </xsl:for-each>
                </xsl:when>
                
                <!-- Case for manuscripts: link to the Handschriftenportal -->
                <xsl:when test="$rsType = ('witness', 'manuscript') and starts-with($rsKey[1], 'lassberg-witness-')">
                    <xsl:for-each select="document('../../../data/register/lassberg-manuscripts.xml')//tei:msDesc[@xml:id = $rsKey]/tei:msIdentifier/tei:altIdentifier[@type = 'hsp']/tei:idno">
                        <xsl:text> </xsl:text><a href="https://handschriftenportal.de/search?hspobjectid={normalize-space(.)}" target="_blank" rel="noopener noreferrer">(HSP)</a>
                    </xsl:for-each>
                </xsl:when>

                <!-- Case for Literature and Witness/Exemplar (see note above) -->
                <xsl:when test="$rsType = ('bibl', 'witness', 'manuscript')">
                    <!-- one link per linked entry: its first idno that is a URL -->
                    <xsl:for-each select="document('../../../data/register/lassberg-literature.xml')//tei:bibl[@xml:id = $rsKey]">
                        <xsl:variable name="link" select="(tei:idno/normalize-space(.)[starts-with(., 'http')])[1]"/>
                        <xsl:if test="$link">
                            <a href="{$link}">📖</a>
                        </xsl:if>
                    </xsl:for-each>

                </xsl:when>
                
                <!-- Default case if none of the above match -->
                <xsl:otherwise>
                    <xsl:text></xsl:text>
                </xsl:otherwise>
            </xsl:choose>
            
            </span>
    </xsl:template>

    <xsl:template match="//tei:additional/tei:surrogates/tei:bibl/tei:ref">
        <xsl:apply-templates/>
    </xsl:template>

    <!-- A reference in the text that the edition resolves to a page of a digitised book
         (docs/TEI.md "Seitengenaue Verweise auf Digitalisate") -->
    <xsl:template match="//tei:ref" mode="#default flowing">
        <a>
            <xsl:if test="@target">
                <xsl:attribute name="href">
                    <xsl:value-of select="@target"/>
                </xsl:attribute>
            </xsl:if>
            <xsl:if test="ancestor::tei:text and starts-with(@target, 'http')">
                <xsl:attribute name="class">letter-ref</xsl:attribute>
                <xsl:attribute name="target">_blank</xsl:attribute>
                <xsl:attribute name="rel">noopener noreferrer</xsl:attribute>
                <xsl:attribute name="title">Open the page in the digitised copy</xsl:attribute>
            </xsl:if>
            <xsl:apply-templates mode="#current"/>
        </a>
    </xsl:template>
    
    <xsl:template match="//tei:licence">
        <a>
            <xsl:if test="@target">
                <xsl:attribute name="href">
                    <xsl:value-of select="@target"/>
                </xsl:attribute>
            </xsl:if>
            <xsl:apply-templates/>
        </a>
    </xsl:template>
    
    

</xsl:stylesheet>
