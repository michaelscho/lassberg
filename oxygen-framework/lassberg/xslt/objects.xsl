<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" version="2.0"
    xmlns:tei="http://www.tei-c.org/ns/1.0"
    xmlns:xs="http://www.w3.org/2001/XMLSchema"
    exclude-result-prefixes="tei xs">

    <xsl:include href="site-shell.xsl"/>

    <xsl:output method="html" indent="yes" doctype-system="about:legacy-compat"/>

    <xsl:param name="letters-base" select="'../../../data/letters/'"/>
    <xsl:param name="letters-register" select="'../../../data/register/lassberg-letters.xml'"/>

    <xsl:variable name="allLetters"
        select="collection(concat($letters-base, '?select=lassberg-letter-????.xml;recurse=no'))"/>
    <xsl:variable name="letterRegister" select="document($letters-register)"/>

    <xsl:template match="/">
        <html lang="en">
            <head>
                <meta charset="UTF-8"/>
                <meta name="viewport" content="width=device-width, initial-scale=1.0"/>
                <title>Objects | The Laßberg Letters</title>

                <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.2.3/dist/css/bootstrap.min.css" rel="stylesheet" integrity="sha384-rbsA2VBKQhggwzxH7pPCaAqO46MgnOM80zW1RWuH61DGLwZJEdK2Kadq2F9CUG65" crossorigin="anonymous"/>
                <link rel="stylesheet" href="https://cdn.datatables.net/1.13.6/css/dataTables.bootstrap5.min.css" />
                <link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/bootstrap-icons@1.10.5/font/bootstrap-icons.css"/>
                <link href="../css/styles.css" rel="stylesheet"/>
                <xsl:call-template name="site-icons">
                    <xsl:with-param name="base" select="'../'"/>
                </xsl:call-template>
            </head>
            <body>
                <xsl:call-template name="site-nav">
                    <xsl:with-param name="base" select="'../'"/>
                    <xsl:with-param name="active" select="'objects'"/>
                </xsl:call-template>

                <header class="page-header">
                    <div class="container">
                        <h1>Objects</h1>
                        <p class="page-lede">Paintings, stained glass, goldsmiths' work and other objects without a text of their own
                            that are mentioned in the Laßberg correspondence. The descriptions are in German.</p>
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
                                    <div class="col-lg col-md-6"><input type="text" class="form-control form-control-sm" id="filter-name" placeholder="Filter by name or location..."/></div>
                                    <div class="col-12 d-flex justify-content-between align-items-center pt-2">
                                        <div class="form-check">
                                            <input class="form-check-input" type="checkbox" id="filterCheckbox"/>
                                            <label class="form-check-label" for="filterCheckbox">Show only objects mentioned in a letter</label>
                                        </div>
                                        <span class="text-muted small" id="filteredCounter"></span>
                                    </div>
                                </div>
                            </div>
                            <div class="card-body">
                                <div class="table-responsive">
                                    <table class="table table-striped table-hover" id="object-table" style="width:100%">
                                        <thead>
                                            <tr>
                                                <th scope="col" style="width: 5%;"></th>
                                                <th scope="col" style="width: 45%;">Name</th>
                                                <th scope="col" style="width: 30%;">Present location</th>
                                                <th scope="col" style="width: 10%;">Letters</th>
                                                <th scope="col" style="width: 10%;">Links</th>
                                            </tr>
                                        </thead>
                                        <tbody>
                                            <xsl:apply-templates select="//tei:object"/>
                                        </tbody>
                                    </table>
                                </div>
                            </div>
                        </div>

                        <div id="details-templates" class="d-none">
                            <xsl:apply-templates select="//tei:object" mode="details"/>
                        </div>
                    </div>
                </main>

                <xsl:call-template name="site-footer">
                    <xsl:with-param name="base" select="'../'"/>
                </xsl:call-template>

                <script src="https://code.jquery.com/jquery-3.7.0.js"></script>
                <script src="https://cdn.datatables.net/1.13.6/js/jquery.dataTables.min.js"></script>
                <script src="https://cdn.datatables.net/1.13.6/js/dataTables.bootstrap5.min.js"></script>
                <script src="https://cdn.jsdelivr.net/npm/bootstrap@5.2.3/dist/js/bootstrap.bundle.min.js"
                    integrity="sha384-kenU1KFdBIe4zVF0s0G1M5b4hcpxyD9F7jL+jjXkk+Q2h455rYXK/7HAuoJl+0I4"
                    crossorigin="anonymous"></script>
                <script src="https://cdn.jsdelivr.net/npm/minisearch@6.3.0/dist/umd/index.min.js"></script>
                <script src="../js/search.js"></script>
                <script src="../js/objects.js"></script>
            </body>
        </html>
    </xsl:template>

    <!-- Letters that mention an object: <ref type="cmif:mentionsObject"> in note[@type='mentioned'] -->
    <xsl:function name="tei:object-refs" as="element()*">
        <xsl:param name="id" as="xs:string"/>
        <xsl:sequence select="$allLetters//tei:note[@type='mentioned']/tei:ref[@type='cmif:mentionsObject'][substring-after(@target,'#') = $id]"/>
    </xsl:function>

    <xsl:template match="tei:object">
        <xsl:variable name="id" select="string(@xml:id)"/>
        <xsl:variable name="ident" select="tei:objectIdentifier"/>
        <xsl:variable name="name" select="normalize-space($ident/tei:objectName)"/>
        <xsl:variable name="refs" select="tei:object-refs($id)"/>
        <xsl:variable name="wd" select="normalize-space($ident/tei:idno[@type = 'wikidata'])"/>
        <tr data-key="{$id}" data-mentions="{count(distinct-values($refs/ancestor::tei:TEI/@xml:id))}" data-name="{$name}">
            <td class="dt-control text-center">
                <button type="button" class="row-expand-btn" aria-label="Show object details" aria-expanded="false">
                    <i class="bi bi-chevron-down"></i>
                </button>
            </td>
            <td lang="de"><xsl:value-of select="$name"/></td>
            <td lang="de"><xsl:value-of select="normalize-space($ident/tei:idno[@type = 'inventory'])"/></td>
            <td><span class="mention-badge"><xsl:value-of select="count(distinct-values($refs/ancestor::tei:TEI/@xml:id))"/></span></td>
            <td>
                <xsl:if test="$wd != ''">
                    <a href="{$wd}" target="_blank" rel="noopener noreferrer">Wikidata</a>
                </xsl:if>
            </td>
        </tr>
    </xsl:template>

    <xsl:template match="tei:object" mode="details">
        <xsl:variable name="id" select="string(@xml:id)"/>
        <xsl:variable name="ident" select="tei:objectIdentifier"/>
        <xsl:variable name="letterIds" select="distinct-values(tei:object-refs($id)/ancestor::tei:TEI/@xml:id)"/>
        <template id="details-{$id}">
            <div class="collapsible-content p-3">
                <xsl:if test="normalize-space(tei:desc) != ''">
                    <p class="mb-2" lang="de"><xsl:value-of select="normalize-space(tei:desc)"/></p>
                </xsl:if>
                <xsl:for-each select="tei:note[@type = 'commentary']">
                    <p class="small mb-2" lang="de"><xsl:value-of select="normalize-space(.)"/></p>
                </xsl:for-each>
                <xsl:if test="normalize-space($ident/tei:idno[@type = 'inventory']) != ''">
                    <div class="detail-section mb-2"><strong>Present location:</strong><xsl:text> </xsl:text><span lang="de"><xsl:value-of select="normalize-space($ident/tei:idno[@type = 'inventory'])"/></span></div>
                </xsl:if>
                <xsl:for-each select="$ident/tei:idno[@type = 'wikidata'][normalize-space(.) != '']">
                    <p class="small mb-2"><a href="{normalize-space(.)}" target="_blank" rel="noopener noreferrer">Wikidata</a></p>
                </xsl:for-each>
                <hr class="my-2"/>
                <h6>Letters</h6>
                <xsl:choose>
                    <xsl:when test="count($letterIds) = 0">
                        <p class="text-muted small mb-0">Not currently linked to any letter.</p>
                    </xsl:when>
                    <xsl:otherwise>
                        <ul class="list-unstyled mb-0 small">
                            <xsl:for-each select="$letterIds">
                                <xsl:sort select="."/>
                                <xsl:call-template name="letter-detail-link">
                                    <xsl:with-param name="letterId" select="."/>
                                </xsl:call-template>
                            </xsl:for-each>
                        </ul>
                    </xsl:otherwise>
                </xsl:choose>
            </div>
        </template>
    </xsl:template>

    <!-- "Sender to recipient, date", linked to the letter page when the edition has the text -->
    <xsl:template name="letter-detail-link">
        <xsl:param name="letterId"/>
        <xsl:variable name="cd" select="$letterRegister//tei:correspDesc[@key = $letterId]"/>
        <xsl:variable name="date" select="normalize-space($cd/tei:correspAction[@type='sent']/tei:date/@when)"/>
        <xsl:variable name="label" select="concat(normalize-space($cd/tei:correspAction[@type='sent']/tei:persName[1]), ' to ', normalize-space($cd/tei:correspAction[@type='received']/tei:persName[1]))"/>
        <li class="mb-1">
            <xsl:choose>
                <xsl:when test="$cd/@change != 'in_register'">
                    <a href="letters/{$letterId}.html"><xsl:value-of select="$label"/></a>
                </xsl:when>
                <xsl:otherwise>
                    <a href="letters.html?q={$letterId}"><xsl:value-of select="$label"/></a>
                </xsl:otherwise>
            </xsl:choose>
            <xsl:if test="$date != ''">, <xsl:value-of select="$date"/></xsl:if>
        </li>
    </xsl:template>

</xsl:stylesheet>
