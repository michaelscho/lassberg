<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" version="2.0"
    xmlns:tei="http://www.tei-c.org/ns/1.0"
    xmlns:xs="http://www.w3.org/2001/XMLSchema"
    exclude-result-prefixes="tei xs">

    <xsl:include href="site-shell.xsl"/>
    

    <xsl:output method="html" indent="yes" doctype-system="about:legacy-compat"/>

    <!-- ===== Parameters for external resources (adjust paths if needed) ===== -->
    <xsl:param name="letters-base" select="'../../../data/letters/'"/>
    <xsl:param name="persons-register" select="'../../../data/register/lassberg-persons.xml'"/>
    <xsl:param name="places-register" select="'../../../data/register/lassberg-places.xml'"/>
    <xsl:param name="literature-register" select="'../../../data/register/lassberg-literature.xml'"/>
    <xsl:param name="manuscripts-register" select="'../../../data/register/lassberg-manuscripts.xml'"/>

    <!-- ===== Main template (keeps your new HTML shell/UI) ===== -->
    <xsl:template match="/">
        <html lang="en">
            <head>
                <meta charset="UTF-8"/>
                <meta name="viewport" content="width=device-width, initial-scale=1.0"/>
                <title>Letters | The Laßberg Letters</title>

                <!-- Bootstrap + DataTables CSS -->
                <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.2.3/dist/css/bootstrap.min.css" rel="stylesheet" integrity="sha384-rbsA2VBKQhggwzxH7pPCaAqO46MgnOM80zW1RWuH61DGLwZJEdK2Kadq2F9CUG65" crossorigin="anonymous"/>
                <link rel="stylesheet" href="https://cdn.datatables.net/1.13.6/css/dataTables.bootstrap5.min.css" />

                <!-- Fonts & Icons -->
                <link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/bootstrap-icons@1.10.5/font/bootstrap-icons.css"/>

                <!-- Your site styles -->
                <link href="../css/styles.css" rel="stylesheet"/>
                <xsl:call-template name="site-icons">
                    <xsl:with-param name="base" select="'../'"/>
                </xsl:call-template>
            </head>
            <body>
                <xsl:call-template name="site-nav">
                    <xsl:with-param name="base" select="'../'"/>
                    <xsl:with-param name="active" select="'letters'"/>
                </xsl:call-template>

                <header class="page-header">
                    <div class="container">
                        <h1>Letters</h1>
                        <p class="page-lede">The register of Laßberg's correspondence. Entries with a transcription link to the letter page.</p>
                    </div>
                </header>

                <main class="pb-4">
                    <div class="container">
                        <div class="site-search">
                            <label for="global-search" class="form-label">Search across letters, persons, places, literature, manuscripts and objects</label>
                                <input type="search" class="form-control" id="global-search" placeholder="e.g. a name, a place, a title, or a word from a letter..." autocomplete="off"/>
                                <div id="letter-search-results" class="list-group mt-2 d-none"></div>
                        </div>
                        <div class="card register-card">
                            <div class="card-header bg-light p-3">
                                <div class="row gy-2 gx-3 align-items-center">
                                    <div class="col-lg col-md-4"><input type="text" class="form-control form-control-sm" id="filter-id" placeholder="Filter by ID..."/></div>
                                    <div class="col-lg col-md-4"><input type="text" class="form-control form-control-sm" id="filter-date" placeholder="Filter by date..."/></div>
                                    <div class="col-lg col-md-4"><input type="text" class="form-control form-control-sm" id="filter-sender" placeholder="Filter by sender..."/></div>
                                    <div class="col-lg col-md-6"><input type="text" class="form-control form-control-sm" id="filter-recipient" placeholder="Filter by recipient..."/></div>
                                    <div class="col-lg col-md-6"><input type="text" class="form-control form-control-sm" id="filter-place" placeholder="Filter by place..."/></div>
                                    <div class="col-lg col-md-12"><input type="text" class="form-control form-control-sm" id="filter-provenance" placeholder="Filter by provenance..."/></div>
                                    <div class="col-12 d-flex justify-content-between align-items-center pt-2">
                                        <div class="d-flex gap-4">
                                            <div class="form-check">
                                                <input class="form-check-input" type="checkbox" id="filterFulltext"/>
                                                <label class="form-check-label" for="filterFulltext">With full text online</label>
                                            </div>
                                            <div class="form-check">
                                                <input class="form-check-input" type="checkbox" id="filterReviewed"/>
                                                <label class="form-check-label" for="filterReviewed">Reviewed editions only</label>
                                            </div>
                                        </div>
                                        <span class="text-muted small" id="filteredCounter"></span>
                                    </div>
                                </div>
                            </div>
                            <div class="card-body">
                                <div class="table-responsive">
                                    <table class="table table-striped table-hover" id="letter-table" style="width:100%">
                                        <thead>
                                            <tr>
                                                <th scope="col" style="width: 5%;"></th>
                                                <th scope="col" style="width: 10%;">ID</th>
                                                <th scope="col" style="width: 10%;">Date</th>
                                                <th scope="col" style="width: 20%;">From</th>
                                                <th scope="col" style="width: 20%;">To</th>
                                                <th scope="col" style="width: 15%;">Place</th>
                                                <th scope="col" style="width: 20%;">Provenance</th>
                                            </tr>
                                        </thead>
                                        <tbody>
                                            <xsl:apply-templates select="//tei:correspDesc"/>
                                        </tbody>
                                    </table>
                                </div>
                            </div>
                        </div>
                        
                        <!-- Pre-rendered details templates generated by XSLT (kept OUTSIDE the table) -->
                        <div id="details-templates" class="d-none">
                            <xsl:apply-templates select="//tei:correspDesc" mode="details"/>
                        </div>
                    </div>
                </main>

                <xsl:call-template name="site-footer">
                    <xsl:with-param name="base" select="'../'"/>
                </xsl:call-template>

                <!-- JS libs -->
                <script src="https://code.jquery.com/jquery-3.7.0.js"></script>
                <script src="https://cdn.datatables.net/1.13.6/js/jquery.dataTables.min.js"></script>
                <script src="https://cdn.datatables.net/1.13.6/js/dataTables.bootstrap5.min.js"></script>
                <script src="https://cdn.jsdelivr.net/npm/bootstrap@5.2.3/dist/js/bootstrap.bundle.min.js"
                    integrity="sha384-kenU1KFdBIe4zVF0s0G1M5b4hcpxyD9F7jL+jjXkk+Q2h455rYXK/7HAuoJl+0I4"
                    crossorigin="anonymous"></script>
                <script src="https://cdn.jsdelivr.net/npm/minisearch@6.3.0/dist/umd/index.min.js"></script>
                <script src="../js/search.js"></script>
                <script src="../js/letters.js"></script>

                
            </body>
        </html>
    </xsl:template>

    <!-- ===== Row template: now resolves *all* data in XSLT (no external JS fetches) ===== -->
    <xsl:template match="tei:correspDesc">
        <xsl:variable name="key" select="@key"/>
        <xsl:variable name="letterPath" select="concat($letters-base, $key, '.xml')"/>
        <xsl:variable name="letterDoc" select="if (doc-available($letterPath)) then doc($letterPath) else ()"/>

        <xsl:variable name="summary" select="$letterDoc//tei:div[@type='summary']"/>
        <xsl:variable name="mentionedPersons" select="$letterDoc//tei:note[@type='mentioned']/tei:ref[@type='cmif:mentionsPerson']"/>
        <xsl:variable name="mentionedPlaces" select="$letterDoc//tei:note[@type='mentioned']/tei:ref[@type='cmif:mentionsPlace']"/>
        <xsl:variable name="mentionedLiterature" select="$letterDoc//tei:note[@type='mentioned']/tei:ref[@type='cmif:mentionsBibl']"/>

        <!-- Also index manuscripts/objects -->
        <xsl:variable name="mentionedManuscripts"
            select="$letterDoc//tei:note[@type='mentioned']/tei:ref[@type=('cmif:mentionsObject','cmif:mentionsMs')]"/>
        
        <!-- Build searchable strings -->
        <xsl:variable name="personNames" as="xs:string*">
            <xsl:for-each select="$mentionedPersons">
                <xsl:for-each select="tokenize(@target, '\s+')">
                    <xsl:variable name="id" select="substring-after(., '#')"/>
                    <xsl:sequence select="normalize-space((
                        doc($persons-register)//tei:person[@xml:id=$id] |
                        doc($persons-register)//tei:personGrp[@xml:id=$id]
                        )/tei:persName[@type='main'])"/>
                </xsl:for-each>
            </xsl:for-each>
        </xsl:variable>
        
        <xsl:variable name="placeNames" as="xs:string*">
            <xsl:for-each select="$mentionedPlaces">
                <xsl:variable name="id" select="substring-after(@target, '#')"/>
                <xsl:sequence select="normalize-space(doc($places-register)//tei:place[@xml:id=$id]/tei:placeName)"/>
            </xsl:for-each>
        </xsl:variable>
        
        <xsl:variable name="litTitles" as="xs:string*">
            <xsl:for-each select="$mentionedLiterature">
                <xsl:variable name="id" select="substring-after(@target, '#')"/>
                <xsl:sequence select="normalize-space(doc($literature-register)//tei:bibl[@xml:id=$id]/tei:title)"/>
            </xsl:for-each>
        </xsl:variable>
        
        <xsl:variable name="msNames" as="xs:string*">
            <xsl:for-each select="$mentionedLiterature[contains(@target, 'lassberg-manuscripts.xml')]">
                <xsl:variable name="id" select="substring-after(@target, '#')"/>
                <xsl:variable name="ms" select="doc($manuscripts-register)//tei:msDesc[@xml:id=$id]/tei:msIdentifier"/>
                <xsl:sequence select="normalize-space(string-join(($ms/tei:msName, $ms/tei:settlement, $ms/tei:repository, $ms/tei:idno[@type='shelfmark']), ' '))"/>
            </xsl:for-each>
        </xsl:variable>

        <xsl:variable name="objectTexts" as="xs:string*">
            <xsl:for-each select="$mentionedManuscripts">
                <xsl:sequence select="normalize-space(.)"/>
            </xsl:for-each>
        </xsl:variable>
        
        <xsl:variable name="summaryText" select="normalize-space(string($summary))"/>
        
        <!-- One combined index for DataTables global search -->
        <xsl:variable name="searchIndex"
            select="normalize-space(string-join(($personNames, $placeNames, $litTitles, $msNames, $objectTexts, $summaryText), ' '))"/>
        
        
        

        <tr data-status="{@change}" data-key="{$key}">
            <xsl:attribute name="data-harris" select="normalize-space(tei:note[@type='nummer_harris'])"/>
            <td class="dt-control text-center">
                <button type="button" class="row-expand-btn" aria-label="Show letter details" aria-expanded="false">
                    <i class="bi bi-chevron-down"></i>
                </button>
                <!-- Hidden text DataTables will index for global search -->
                <span class="d-none dt-search-index">
                    <xsl:value-of select="$searchIndex"/>
                </span>
            </td>
            
            <td><xsl:value-of select="$key"/></td>
            <td><xsl:value-of select="normalize-space(tei:correspAction[@type='sent']/tei:date/@when)"/>
                <xsl:if test="tei:note[@type='dating']/tei:date/@when">
                    <xsl:text> (possibly </xsl:text><xsl:value-of select="(tei:note[@type='dating']/tei:date/@when)[1]"/><xsl:text>)</xsl:text>
                </xsl:if>
            </td>
            <td><xsl:apply-templates select="tei:correspAction[@type='sent']/tei:persName"/></td>
            <td><xsl:apply-templates select="tei:correspAction[@type='received']/tei:persName"/></td>
            <td><xsl:apply-templates select="tei:correspAction[@type='sent']/tei:placeName"/></td>
            <td>
                <xsl:value-of select="normalize-space(tei:note[@type='aufbewahrungsort'])"/>, 
                <xsl:value-of select="normalize-space(tei:note[@type='aufbewahrungsinstitution'])"/>
            </td>
        </tr>
    </xsl:template>

    <!-- ===== Inline element templates ===== -->
    <xsl:template match="tei:persName">
        <xsl:choose>
            <xsl:when test="@ana and normalize-space(@ana) != ''">
                <a href="{@ana}"><xsl:value-of select="normalize-space(.)"/></a>
            </xsl:when>
            <xsl:otherwise>
                <xsl:value-of select="normalize-space(.)"/>
                <xsl:if test="@ref">
                    <a href="{@ref}" target="_blank" class="ms-1" title="GND">
                        <img src="https://upload.wikimedia.org/wikipedia/commons/8/8e/Logo_Gemeinsame_Normdatei_%28GND%29.svg" alt="GND" height="12"/>
                    </a>
                </xsl:if>
            </xsl:otherwise>
        </xsl:choose>
    </xsl:template>

    <xsl:template match="tei:placeName">
        <xsl:value-of select="normalize-space(.)"/>
        <xsl:if test="@ref">
            <a href="{@ref}" target="_blank" class="ms-1" title="Wikidata">
                <img src="https://upload.wikimedia.org/wikipedia/commons/f/ff/Wikidata-logo.svg" alt="Wikidata" height="12"/>
            </a>
        </xsl:if>
    </xsl:template>

    
    <!-- ===== Details template mode: XSLT computes the HTML snippet once per letter ===== -->
    <!-- ===== Details template mode: XSLT computes the HTML snippet once per letter ===== -->
    <xsl:template match="tei:correspDesc" mode="details">
        <xsl:variable name="key" select="@key"/>
        <xsl:variable name="letterPath" select="concat($letters-base, $key, '.xml')"/>
        <xsl:variable name="letterDoc" select="if (doc-available($letterPath)) then doc($letterPath) else ()"/>
        <xsl:variable name="summary" select="$letterDoc//tei:div[@type='summary']"/>
        <xsl:variable name="mentionedPersons"   select="$letterDoc//tei:note[@type='mentioned']/tei:ref[@type='cmif:mentionsPerson']"/>
        <xsl:variable name="mentionedPlaces"    select="$letterDoc//tei:note[@type='mentioned']/tei:ref[@type='cmif:mentionsPlace']"/>
        <!-- CMIF has no dedicated witness category, so both abstract works and manuscript/print
             exemplars use cmif:mentionsBibl (docs/TEI.md, "<correspAction> und <note
             type=\"mentioned\">"); Werk vs. Exemplar is distinguished by which register file the
             @target points into, not by a separate CMIF @type. -->
        <xsl:variable name="mentionedBibl" select="$letterDoc//tei:note[@type='mentioned']/tei:ref[@type='cmif:mentionsBibl']"/>
        <xsl:variable name="mentionedLiterature" select="$mentionedBibl[contains(@target, 'lassberg-literature.xml')]"/>
        <xsl:variable name="mentionedManuscripts" select="$mentionedBibl[contains(@target, 'lassberg-manuscripts.xml')]"/>

        <xsl:variable name="resolvedBibl" as="element(tei:bibl)*">
            <xsl:for-each select="$mentionedLiterature">
                <xsl:variable name="targetId" select="substring-after(@target,'#')"/>
                <xsl:sequence select="doc($literature-register)//tei:bibl[@xml:id=$targetId]"/>
            </xsl:for-each>
        </xsl:variable>

        <xsl:variable name="resolvedWitnesses" as="element(tei:msDesc)*">
            <xsl:for-each select="$mentionedManuscripts">
                <xsl:variable name="targetId" select="substring-after(@target,'#')"/>
                <xsl:sequence select="doc($manuscripts-register)//tei:msDesc[@xml:id=$targetId]"/>
            </xsl:for-each>
        </xsl:variable>
        
        <template id="details-{$key}">
            <div class="collapsible-content p-3">
                
                <!-- LEFT/RIGHT STACK (Signatur, Harris, Journal, Druck, Scan) -->
                <div class="row">
                    <!-- Left Stack -->
                    <div class="col-md-6">
                        <div class="detail-section mb-3">
                            <strong>Shelfmark: </strong>
                            <span class="text-muted">
                                <xsl:value-of select="normalize-space(tei:note[@type='signatur'])"/>
                            </span>
                        </div>
                        <div class="detail-section mb-3">
                            <strong>Harris: </strong>
                            <span class="text-muted">
                                <xsl:value-of select="normalize-space(tei:note[@type='nummer_harris'])"/>
                            </span>
                        </div>
                        <div class="detail-section mb-3">
                            <strong>Journal: </strong>
                            <span class="text-muted">
                                <xsl:value-of select="normalize-space(tei:note[@type='journalnummer'])"/>
                            </span>
                        </div>
                    </div>
                    
                    <!-- Right Stack -->
                    <div class="col-md-6">
                        <div class="detail-section mb-3">
                            <strong>Printed in: </strong>
                            <xsl:variable name="pub" select="tei:note[@type='published_in']"/>
                            <xsl:choose>
                                <xsl:when test="$pub/@target">
                                    <a href="{$pub/@target}">
                                        <xsl:value-of select="normalize-space($pub)"/>
                                    </a>
                                </xsl:when>
                                <xsl:otherwise>
                                    <span class="text-muted">
                                        <xsl:value-of select="normalize-space($pub)"/>
                                    </span>
                                </xsl:otherwise>
                            </xsl:choose>
                        </div>
                        
                        <div class="detail-section mb-3">
                            <strong>Scan: </strong>
                            <xsl:variable name="scan" select="normalize-space(tei:note[@type='url_facsimile'])"/>
                            <xsl:choose>
                                <xsl:when test="string-length($scan) &gt; 0">
                                    <a href="{$scan}">
                                        <xsl:value-of select="$scan"/>
                                    </a>
                                </xsl:when>
                                <xsl:otherwise><span class="text-muted"> - </span></xsl:otherwise>
                            </xsl:choose>
                        </div>
                        
                        <xsl:if test="tei:note[@type='transcription']">
                            <div class="detail-section mb-3">
                                <strong>Transcription: </strong>
                                <xsl:for-each select="tei:note[@type='transcription']">
                                    <xsl:if test="position() &gt; 1"><br/></xsl:if>
                                    <xsl:choose>
                                        <xsl:when test="@target">
                                            <a href="{@target}"><xsl:value-of select="normalize-space(.)"/></a>
                                        </xsl:when>
                                        <xsl:otherwise><xsl:value-of select="normalize-space(.)"/></xsl:otherwise>
                                    </xsl:choose>
                                    <xsl:choose>
                                        <xsl:when test="@ana = 'gt'">
                                            <span class="badge bg-success ms-2" title="Every line checked against the scan and corrected">Ground Truth</span>
                                        </xsl:when>
                                        <xsl:when test="@ana = 'unchecked'">
                                            <span class="badge bg-warning text-dark ms-2" title="Automatically produced text (Kraken + Gemini), not checked against the scan and not corrected">Machine, unchecked</span>
                                        </xsl:when>
                                        <xsl:when test="@ana = 'silver'">
                                            <span class="badge bg-secondary ms-2" title="Complete text, not checked line by line against the scan">Silver standard (unchecked)</span>
                                        </xsl:when>
                                    </xsl:choose>
                                </xsl:for-each>
                            </div>
                        </xsl:if>
                    </div>
                </div>
                
                <hr class="my-2"/>
                
                <!-- SUMMARY -->
                <h6>Summary</h6>
                <p class="text-muted small mb-3">
                    <xsl:choose>
                        <xsl:when test="$letterDoc">
                            <xsl:value-of select="normalize-space(string($summary))"/>
                        </xsl:when>
                        <xsl:otherwise>No summary available.</xsl:otherwise>
                    </xsl:choose>
                    <xsl:text> </xsl:text>
                    <span class="fst-italic">(This summary was generated automatically.)</span>
                </p>
                
                <!-- MENTIONED ENTITIES -->

            <div class="accordion mt-3" id="acc-{$key}">
                
                <!-- Personen -->
                <div class="accordion-item">
                    <h2 class="accordion-header" id="acc-{$key}-head-persons">
                        <button class="accordion-button collapsed" type="button"
                            data-bs-toggle="collapse" data-bs-target="#acc-{$key}-collapse-persons"
                            aria-expanded="false" aria-controls="acc-{$key}-collapse-persons">
                            Persons mentioned
                        </button>
                    </h2>
                    <div id="acc-{$key}-collapse-persons" class="accordion-collapse collapse"
                        aria-labelledby="acc-{$key}-head-persons" data-bs-parent="#acc-{$key}">
                        <div class="accordion-body">
                            <ul class="list-unstyled mb-0">
                                <xsl:for-each select="$mentionedPersons">
                                    <xsl:for-each select="tokenize(@target, '\s+')">
                                        <xsl:variable name="targetId" select="substring-after(., '#')"/>
                                        <xsl:variable name="person"
                                            select="doc($persons-register)//tei:person[@xml:id=$targetId] |
                                            doc($persons-register)//tei:personGrp[@xml:id=$targetId]"/>
                                        <li class="mb-2">
                                            <xsl:choose>
                                                <xsl:when test="$person">
                                                    <xsl:variable name="ext" select="string(($person/tei:ref[@target])[1]/@target)"/>
                                                    <xsl:choose>
                                                        <xsl:when test="$ext"><a href="{$ext}"><xsl:value-of select="$person/tei:persName[@type='main']"/></a></xsl:when>
                                                        <xsl:otherwise><xsl:value-of select="$person/tei:persName[@type='main']"/></xsl:otherwise>
                                                    </xsl:choose>
                                                    <xsl:text> (</xsl:text><xsl:value-of select="$person/@type"/><xsl:text>)</xsl:text>
                                                    <xsl:if test="$person/@ref">
                                                        <a class="ms-1" href="{string($person/@ref)}"><img src="https://upload.wikimedia.org/wikipedia/commons/8/8e/Logo_Gemeinsame_Normdatei_%28GND%29.svg" alt="GND" height="12"/></a>
                                                    </xsl:if>
                                                </xsl:when>
                                                <xsl:otherwise><em>Person not found</em></xsl:otherwise>
                                            </xsl:choose>
                                        </li>
                                    </xsl:for-each>
                                </xsl:for-each>
                            </ul>
                        </div>
                    </div>
                </div>
                
                <!-- Orte -->
                <div class="accordion-item">
                    <h2 class="accordion-header" id="acc-{$key}-head-places">
                        <button class="accordion-button collapsed" type="button"
                            data-bs-toggle="collapse" data-bs-target="#acc-{$key}-collapse-places"
                            aria-expanded="false" aria-controls="acc-{$key}-collapse-places">
                            Places mentioned
                        </button>
                    </h2>
                    <div id="acc-{$key}-collapse-places" class="accordion-collapse collapse"
                        aria-labelledby="acc-{$key}-head-places" data-bs-parent="#acc-{$key}">
                        <div class="accordion-body">
                            <ul class="list-unstyled mb-0">
                                <xsl:for-each select="$mentionedPlaces">
                                    <xsl:variable name="targetId" select="substring-after(@target, '#')"/>
                                    <xsl:variable name="place" select="doc($places-register)//tei:place[@xml:id=$targetId]"/>
                                    <li class="mb-2">
                                        <xsl:choose>
                                            <xsl:when test="$place">
                                                <xsl:value-of select="$place/tei:placeName"/>
                                                <xsl:if test="$place/tei:placeName/@ref">
                                                    <a class="ms-1" href="{string($place/tei:placeName/@ref)}">
                                                        <img src="https://upload.wikimedia.org/wikipedia/commons/f/ff/Wikidata-logo.svg" alt="Wikidata" height="12"/>
                                                    </a>
                                                </xsl:if>
                                                <xsl:variable name="geo" select="tokenize(normalize-space($place/tei:location/tei:geo), ',')"/>
                                                <xsl:if test="count($geo) = 2">
                                                    <a class="ms-2" href="https://www.openstreetmap.org/?mlat={normalize-space($geo[1])}&amp;mlon={normalize-space($geo[2])}">Show on OSM</a>
                                                </xsl:if>
                                            </xsl:when>
                                            <xsl:otherwise><em>Place not found</em></xsl:otherwise>
                                        </xsl:choose>
                                    </li>
                                </xsl:for-each>
                            </ul>
                        </div>
                    </div>
                </div>
                
                <!-- Manuscripts and Objects -->
                <div class="accordion-item">
                    <h2 class="accordion-header" id="acc-{$key}-head-objs">
                        <button class="accordion-button collapsed" type="button"
                            data-bs-toggle="collapse" data-bs-target="#acc-{$key}-collapse-objs"
                            aria-expanded="false" aria-controls="acc-{$key}-collapse-objs">
                            Manuscripts
                        </button>
                    </h2>
                    <div id="acc-{$key}-collapse-objs" class="accordion-collapse collapse"
                        aria-labelledby="acc-{$key}-head-objs" data-bs-parent="#acc-{$key}">
                        <div class="accordion-body">
                            <ul class="list-unstyled mb-0">
                                <!-- Legacy witnesses from lassberg-manuscripts.xml (never actually
                                     populated in practice, see docs/TEI.md) -->
                                <xsl:for-each select="$resolvedWitnesses">
                                    <xsl:variable name="ident" select="tei:msIdentifier"/>
                                    <xsl:variable name="hspId" select="normalize-space($ident/tei:altIdentifier[@type='hsp']/tei:idno)"/>
                                    <xsl:variable name="where" select="string-join(($ident/tei:settlement, $ident/tei:repository, $ident/tei:idno[@type='shelfmark'])[normalize-space(.) != ''], ', ')"/>
                                    <li class="mb-2">
                                        <a href="manuscripts.html?q={encode-for-uri(if (normalize-space($ident/tei:msName) != '') then normalize-space($ident/tei:msName) else $where)}">
                                            <xsl:value-of select="if (normalize-space($ident/tei:msName) != '') then normalize-space($ident/tei:msName) else $where"/>
                                        </a>
                                        <xsl:if test="normalize-space($ident/tei:msName) != '' and $where != ''">
                                            <span class="text-muted"> (<xsl:value-of select="$where"/>)</span>
                                        </xsl:if>
                                        <xsl:if test="$hspId != ''">
                                            <xsl:text> </xsl:text>
                                            <a href="https://handschriftenportal.de/search?hspobjectid={$hspId}" target="_blank" rel="noopener noreferrer">(HSP)</a>
                                        </xsl:if>
                                    </li>
                                </xsl:for-each>
                                <!-- Current convention (since 2026-07-14): manuscript/print/charter
                                     exemplars live in lassberg-literature.xml as <bibl type="charter">,
                                     linked from the letter with <rs type="witness">, see docs/TEI.md
                                     "Handschriften- und Druckexemplare, Urkunden". -->
                                <xsl:for-each select="$resolvedBibl[@type='charter']">
                                    <li class="mb-2">
                                        <xsl:value-of select="tei:title"/>
                                        <xsl:if test="normalize-space(tei:date)">
                                            <xsl:text> (</xsl:text><xsl:value-of select="tei:date"/><xsl:text>)</xsl:text>
                                        </xsl:if>
                                        <xsl:variable name="idnoLink" select="normalize-space(tei:idno[1])"/>
                                        <xsl:if test="starts-with($idnoLink, 'http')">
                                            <xsl:text> </xsl:text>
                                            <a href="{$idnoLink}" target="_blank" rel="noopener noreferrer">🔗</a>
                                        </xsl:if>
                                    </li>
                                </xsl:for-each>
                                <xsl:if test="not($resolvedWitnesses) and not($resolvedBibl[@type='charter'])">
                                    <li class="text-muted">No manuscripts or printed copies recorded.</li>
                                </xsl:if>
                            </ul>
                        </div>
                    </div>
                </div>

                <!-- Objects (lassberg-objects.xml), shown only when the letter mentions one -->
                <xsl:variable name="mentionedObjects" select="$letterDoc//tei:note[@type='mentioned']/tei:ref[@type='cmif:mentionsObject']"/>
                <xsl:if test="$mentionedObjects">
                    <div class="accordion-item">
                        <h2 class="accordion-header" id="acc-{$key}-head-things">
                            <button class="accordion-button collapsed" type="button"
                                data-bs-toggle="collapse" data-bs-target="#acc-{$key}-collapse-things"
                                aria-expanded="false" aria-controls="acc-{$key}-collapse-things">
                                Objects
                            </button>
                        </h2>
                        <div id="acc-{$key}-collapse-things" class="accordion-collapse collapse"
                            aria-labelledby="acc-{$key}-head-things" data-bs-parent="#acc-{$key}">
                            <div class="accordion-body">
                                <ul class="list-unstyled mb-0">
                                    <xsl:for-each select="$mentionedObjects">
                                        <xsl:variable name="obj" select="doc('../../../data/register/lassberg-objects.xml')//tei:object[@xml:id = substring-after(current()/@target, '#')]"/>
                                        <xsl:variable name="objName" select="if ($obj) then normalize-space($obj/tei:objectIdentifier/tei:objectName) else normalize-space(tei:rs)"/>
                                        <xsl:variable name="held" select="normalize-space($obj/tei:objectIdentifier/tei:idno[@type = 'inventory'])"/>
                                        <li class="mb-2">
                                            <a lang="de" href="objects.html?q={encode-for-uri($objName)}"><xsl:value-of select="$objName"/></a>
                                            <xsl:if test="$held != ''"><span class="text-muted"> (<xsl:value-of select="$held"/>)</span></xsl:if>
                                        </li>
                                    </xsl:for-each>
                                </ul>
                            </div>
                        </div>
                    </div>
                </xsl:if>

                <!-- Literatur (split into Historical Sources / Contemporary Literature) -->
                <div class="accordion-item">
                    <h2 class="accordion-header" id="acc-{$key}-head-lit">
                        <button class="accordion-button collapsed" type="button"
                            data-bs-toggle="collapse" data-bs-target="#acc-{$key}-collapse-lit"
                            aria-expanded="false" aria-controls="acc-{$key}-collapse-lit">
                            Literature mentioned
                        </button>
                    </h2>
                    <div id="acc-{$key}-collapse-lit" class="accordion-collapse collapse"
                        aria-labelledby="acc-{$key}-head-lit" data-bs-parent="#acc-{$key}">
                        <div class="accordion-body">
                            
                            <!-- Historical Sources -->
                            <strong>Historical sources</strong>
                            <ul class="list-unstyled">
                                <xsl:for-each select="$resolvedBibl[@type='historicalSource']">
                                    <li class="mb-2">
                                        <xsl:variable name="authors">
                                            <xsl:for-each select="tei:author">
                                                <xsl:variable name="authorRef" select="substring-after(@key, '#')"/>
                                                <xsl:variable name="authorName" select="doc($persons-register)//tei:person[@xml:id = $authorRef]/tei:persName/text()"/>
                                                <xsl:value-of select="$authorName"/>
                                                <xsl:if test="position() != last()"><xsl:text>; </xsl:text></xsl:if>
                                            </xsl:for-each>
                                        </xsl:variable>
                                        
                                        <xsl:if test="normalize-space($authors) != ''">
                                            <xsl:value-of select="normalize-space($authors)"/><xsl:text>: </xsl:text>
                                        </xsl:if>
                                        
                                        <xsl:value-of select="tei:title"/>
                                        <xsl:if test="not(ends-with(normalize-space(tei:title), '.'))"><xsl:text>.</xsl:text></xsl:if>
                                        
                                        <!-- Link badges from typed idnos -->
                                        <xsl:variable name="gnd" select="normalize-space(tei:idno[@type='gnd'][1])"/>
                                        <xsl:variable name="hc"  select="normalize-space(tei:idno[@type='handschriftencensus'][1])"/>
                                        <xsl:variable name="gq"  select="normalize-space(tei:idno[@type='geschichtsquellen'][1])"/>
                                        
                                        <!-- Only show links for these known types; otherwise show nothing -->
                                        <xsl:if test="$gnd != '' or $hc != '' or $gq != ''">
                                            <xsl:text> </xsl:text>
                                            <xsl:if test="$gnd != ''">
                                                <a href="{$gnd}" target="_blank" rel="noopener noreferrer">GND</a>
                                            </xsl:if>
                                            <xsl:if test="$hc != ''">
                                                <xsl:text> </xsl:text>
                                                <a href="{$hc}" target="_blank" rel="noopener noreferrer">Handschriftencensus</a>
                                            </xsl:if>
                                            <xsl:if test="$gq != ''">
                                                <xsl:text> </xsl:text>
                                                <a href="{$gq}" target="_blank" rel="noopener noreferrer">Geschichtsquellen</a>
                                            </xsl:if>
                                        </xsl:if>
                                        
                                    </li>
                                </xsl:for-each>
                            </ul>
                            
                            
                            <!-- Contemporary Literature -->
                            <strong>Contemporary literature</strong>
                            <ul class="list-unstyled mb-0">
                                <xsl:for-each select="$resolvedBibl[@type='contemporaryPublication']">
                                    <li class="mb-2">
                                        <!-- REPLACE your current $authors block with this normalized version -->
                                        <xsl:variable name="authors">
                                            <xsl:for-each select="tei:author">
                                                <xsl:variable name="authorRef"  select="substring-after(@key, '#')"/>
                                                <xsl:variable name="authorName" select="doc($persons-register)//tei:person[@xml:id = $authorRef]/tei:persName/text()"/>
                                                <!-- normalize: trim, remove any semicolons within the name -->
                                                <xsl:variable name="raw"    select="normalize-space($authorName)"/>
                                                <xsl:variable name="noSemi" select="translate($raw, ';', '')"/>
                                                <xsl:choose>
                                                    <!-- if in 'Last, First ...' form, flip to 'First ... Last' and strip inner commas -->
                                                    <xsl:when test="contains($noSemi, ',')">
                                                        <xsl:variable name="last"       select="normalize-space(substring-before($noSemi, ','))"/>
                                                        <xsl:variable name="firstPart"  select="normalize-space(substring-after($noSemi, ','))"/>
                                                        <xsl:variable name="firstClean" select="normalize-space(translate($firstPart, ',', ''))"/>
                                                        <xsl:value-of select="concat($firstClean, ' ', $last)"/>
                                                    </xsl:when>
                                                    <!-- otherwise keep as-is (already 'First Last') -->
                                                    <xsl:otherwise>
                                                        <xsl:value-of select="$noSemi"/>
                                                    </xsl:otherwise>
                                                </xsl:choose>
                                                <!-- separator between multiple authors -->
                                                <xsl:if test="position() != last()"><xsl:text>; </xsl:text></xsl:if>
                                            </xsl:for-each>
                                        </xsl:variable>
                                        
                                        <xsl:if test="normalize-space($authors) != ''">
                                            <xsl:value-of select="normalize-space($authors)"/><xsl:text>: </xsl:text>
                                        </xsl:if>
                                        <xsl:value-of select="tei:title"/>
                                        <xsl:if test="not(ends-with(normalize-space(tei:title), '.'))"><xsl:text>.</xsl:text></xsl:if>
                                        <xsl:variable name="gnd" select="normalize-space(tei:idno[@type='gnd'][1])"/>
                                        <xsl:if test="$gnd != ''">
                                            <xsl:text> </xsl:text>
                                            <a href="{$gnd}" target="_blank" rel="noopener noreferrer">
                                                GND
                                            </a>
                                            
                                        </xsl:if>
                                        
                                    </li>
                                </xsl:for-each>
                            </ul>
                            
                        </div>
                    </div>
                </div>
                
            </div>
            
                
                <!-- Link to the letter page (docs/TEI.md "Letter status model"):
                     online_*  = reviewed + published edition (primary button)
                     preview_* = unreviewed working text, page carries a preview banner -->
                <xsl:choose>
                    <xsl:when test="starts-with(@change, 'online')">
                        <a href="letters/{$key}.html"
                            class="btn btn-primary btn-sm mt-3"
                            target="_blank" rel="noopener noreferrer">
                            <xsl:text>Open Full Letter Page</xsl:text>
                            <xsl:if test="@change = 'online_print'"> (from printed edition)</xsl:if>
                        </a>
                    </xsl:when>
                    <xsl:when test="starts-with(@change, 'preview') and tei:note[@type='transcription'][@subtype='own'][@ana='unchecked']">
                        <a href="letters/{$key}.html"
                            class="btn btn-outline-warning btn-sm mt-3"
                            target="_blank" rel="noopener noreferrer">Open Machine Transcription (unchecked)</a>
                    </xsl:when>
                    <xsl:when test="starts-with(@change, 'preview')">
                        <a href="letters/{$key}.html"
                            class="btn btn-outline-secondary btn-sm mt-3"
                            target="_blank" rel="noopener noreferrer">Open Letter Preview (unreviewed)</a>
                    </xsl:when>
                    <xsl:otherwise/>
                </xsl:choose>
                
            </div>
        </template>
    </xsl:template>
    

</xsl:stylesheet>