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
                <title>Literature | The Laßberg Letters</title>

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
                    <xsl:with-param name="active" select="'literature'"/>
                </xsl:call-template>

                <header class="page-header">
                    <div class="container">
                        <h1>Literature</h1>
                        <p class="page-lede">Medieval and early modern texts, and the editions and studies of Laßberg's time,
                            that the letters mention. An entry is a work, an edition or a single charter. Notes on the entries are in German.</p>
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
                                    <div class="col-lg-3 col-md-6">
                                        <select class="form-select form-select-sm" id="filter-type" aria-label="Filter by kind">
                                            <option value="">All kinds</option>
                                            <option>Source</option>
                                            <option>Publication</option>
                                            <option>Charter</option>
                                            <option>Not identified</option>
                                        </select>
                                    </div>
                                    <div class="col-lg col-md-6"><input type="text" class="form-control form-control-sm" id="filter-name" placeholder="Filter by author or title..."/></div>
                                    <div class="col-12 d-flex justify-content-between align-items-center pt-2">
                                        <div class="form-check">
                                            <input class="form-check-input" type="checkbox" id="filterCheckbox"/>
                                            <label class="form-check-label" for="filterCheckbox">Show only entries mentioned in a letter</label>
                                        </div>
                                        <span class="text-muted small" id="filteredCounter"></span>
                                    </div>
                                </div>
                            </div>
                            <div class="card-body">
                                <div class="table-responsive">
                                    <table class="table table-striped table-hover" id="literature-table" style="width:100%">
                                        <thead>
                                            <tr>
                                                <th scope="col" style="width: 5%;"></th>
                                                <th scope="col" style="width: 22%;">Author or editor</th>
                                                <th scope="col" style="width: 38%;">Title</th>
                                                <th scope="col" style="width: 12%;">Place</th>
                                                <th scope="col" style="width: 9%;">Date</th>
                                                <th scope="col" style="width: 8%;">Kind</th>
                                                <th scope="col" style="width: 6%;">Letters</th>
                                            </tr>
                                        </thead>
                                        <tbody>
                                            <xsl:apply-templates select="//tei:listBibl/tei:bibl[@xml:id]"/>
                                        </tbody>
                                    </table>
                                </div>
                            </div>
                        </div>

                        <div id="details-templates" class="d-none">
                            <xsl:apply-templates select="//tei:listBibl/tei:bibl[@xml:id]" mode="details"/>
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
                <script src="../js/literature.js"></script>
            </body>
        </html>
    </xsl:template>

    <xsl:variable name="persons" select="document('../../../data/register/lassberg-persons.xml')"/>
    <xsl:variable name="allBibl" select="//tei:listBibl/tei:bibl[@xml:id]"/>

    <!-- Keys are written with or without the register path. Only the id counts. -->
    <xsl:function name="tei:id-of" as="xs:string">
        <xsl:param name="key"/>
        <xsl:sequence select="if (contains($key, '#')) then substring-after($key, '#') else string($key)"/>
    </xsl:function>

    <xsl:function name="tei:kind" as="xs:string">
        <xsl:param name="b" as="element()"/>
        <xsl:sequence select="if ($b/@type = 'historicalSource') then 'Source'
            else if ($b/@type = 'contemporaryPublication') then 'Publication'
            else if ($b/@type = 'charter') then 'Charter' else 'Not identified'"/>
    </xsl:function>

    <xsl:function name="tei:names" as="xs:string">
        <xsl:param name="b" as="element()"/>
        <xsl:sequence select="string-join((for $a in $b/tei:author[normalize-space(.) != ''] return normalize-space($a),
            for $e in $b/tei:editor[normalize-space(.) != ''] return concat(normalize-space($e), ' (ed.)')), '; ')"/>
    </xsl:function>

    <xsl:function name="tei:label" as="xs:string">
        <xsl:param name="b" as="element()?"/>
        <xsl:sequence select="if (empty($b)) then '' else string-join((tei:names($b)[. != ''], normalize-space($b/tei:title)), ': ')"/>
    </xsl:function>

    <xsl:template match="tei:bibl">
        <xsl:variable name="id" select="@xml:id"/>
        <xsl:variable name="refs" select="$allLetters//tei:note[@type='mentioned']/tei:ref[@type='cmif:mentionsBibl'][substring-after(@target,'#') = $id]"/>
        <tr data-key="{$id}" data-mentions="{count($refs)}" data-name="{normalize-space(tei:title)}">
            <td class="dt-control text-center">
                <button type="button" class="row-expand-btn" aria-label="Show details" aria-expanded="false">
                    <i class="bi bi-chevron-down"></i>
                </button>
            </td>
            <td><xsl:value-of select="tei:names(.)"/></td>
            <td><xsl:value-of select="normalize-space(tei:title)"/><xsl:if test="@ana = 'needs-review'"> <span class="badge bg-warning text-dark" title="entry under review">?</span></xsl:if></td>
            <td><xsl:value-of select="normalize-space(tei:pubPlace[1])"/></td>
            <td><xsl:value-of select="normalize-space(tei:date[1])"/></td>
            <td><xsl:value-of select="tei:kind(.)"/></td>
            <td><span class="mention-badge"><xsl:value-of select="count($refs)"/></span></td>
        </tr>
    </xsl:template>

    <xsl:template match="tei:bibl" mode="details">
        <xsl:variable name="id" select="@xml:id"/>
        <xsl:variable name="refs" select="$allLetters//tei:note[@type='mentioned']/tei:ref[@type='cmif:mentionsBibl'][substring-after(@target,'#') = $id]"/>
        <xsl:variable name="letterIds" select="distinct-values($refs/ancestor::tei:TEI/@xml:id)"/>
        <xsl:variable name="contains" select="$allBibl[tei:relatedItem[substring-after(@target, '#') = $id]]"/>
        <template id="details-{$id}">
            <div class="collapsible-content p-3">
                <xsl:for-each select="(tei:author | tei:editor)[normalize-space(.) != '']">
                    <xsl:variable name="p" select="$persons//tei:person[@xml:id = tei:id-of(current()/@key)]"/>
                    <div class="detail-section mb-1 small">
                        <span class="text-muted"><xsl:value-of select="if (self::tei:editor) then 'Editor: ' else 'Author: '"/></span>
                        <xsl:choose>
                            <xsl:when test="$p">
                                <a href="persons.html?q={encode-for-uri(normalize-space(($p/tei:persName)[1]))}"><xsl:value-of select="normalize-space(.)"/></a>
                            </xsl:when>
                            <xsl:otherwise><xsl:value-of select="normalize-space(.)"/></xsl:otherwise>
                        </xsl:choose>
                    </div>
                </xsl:for-each>
                <xsl:for-each select="tei:relatedItem">
                    <xsl:variable name="t" select="$allBibl[@xml:id = substring-after(current()/@target, '#')]"/>
                    <div class="detail-section mb-1 small">
                        <span class="text-muted"><xsl:value-of select="if (@type = 'printedIn') then 'Printed in: ' else 'Part of: '"/></span>
                        <a href="literature.html?q={encode-for-uri(normalize-space($t/tei:title))}"><xsl:value-of select="tei:label($t)"/></a>
                    </div>
                </xsl:for-each>
                <xsl:if test="$contains">
                    <div class="detail-section mb-1 small">
                        <span class="text-muted">Contains: </span>
                        <xsl:for-each select="$contains">
                            <a href="literature.html?q={encode-for-uri(normalize-space(tei:title))}"><xsl:value-of select="normalize-space(tei:title)"/></a>
                            <xsl:if test="position() != last()">, </xsl:if>
                        </xsl:for-each>
                    </div>
                </xsl:if>
                <xsl:for-each select="tei:idno[starts-with(normalize-space(.), 'http')]">
                    <div class="detail-section mb-1 small">
                        <span class="text-muted"><xsl:value-of select="if (@type = 'varia') then 'link' else @type"/>: </span>
                        <a href="{normalize-space(.)}" target="_blank" rel="noopener noreferrer"><xsl:value-of select="normalize-space(.)"/></a>
                    </div>
                </xsl:for-each>
                <xsl:for-each select="tei:note[@type = 'edition']">
                    <p class="small mt-2 mb-2" lang="de"><span class="text-muted">Editions: </span><xsl:value-of select="normalize-space(.)"/></p>
                </xsl:for-each>
                <p class="small mb-2 mt-2"><a href="explore.html?node={$id}" class="btn btn-outline-secondary btn-sm">Show network graph</a></p>
                <xsl:for-each select="tei:note[@type = 'commentary']">
                    <p class="small mt-2 mb-2" lang="de"><xsl:value-of select="normalize-space(.)"/></p>
                </xsl:for-each>
                <xsl:if test="@ana = 'needs-review' or @ana = 'projected'">
                    <div class="alert alert-warning py-2 px-3 small" lang="de">
                        <span lang="en"><xsl:value-of select="if (@ana = 'projected') then 'Announced in a letter. A publication is not confirmed. ' else 'This entry is still under review. '"/></span>
                    </div>
                </xsl:if>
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
                                    <xsl:with-param name="role" select="'Mentioned'"/>
                                </xsl:call-template>
                            </xsl:for-each>
                        </ul>
                    </xsl:otherwise>
                </xsl:choose>
            </div>
        </template>
    </xsl:template>

    <xsl:template name="letter-detail-link">
        <xsl:param name="letterId"/>
        <xsl:param name="role"/>
        <xsl:variable name="cd" select="$letterRegister//tei:correspDesc[@key = $letterId]"/>
        <xsl:variable name="date" select="normalize-space($cd/tei:correspAction[@type='sent']/tei:date/@when)"/>
        <li class="mb-1">
            <span class="text-muted"><xsl:value-of select="$role"/>: </span>
            <xsl:choose>
                <xsl:when test="$cd/@change != 'in_register'">
                    <a href="letters/{$letterId}.html" target="_blank" rel="noopener noreferrer"><xsl:value-of select="$letterId"/></a>
                </xsl:when>
                <xsl:otherwise>
                    <a href="letters.html?q={$letterId}"><xsl:value-of select="$letterId"/></a>
                </xsl:otherwise>
            </xsl:choose>
            <xsl:if test="$date != ''"> (<xsl:value-of select="$date"/>)</xsl:if>
        </li>
    </xsl:template>

</xsl:stylesheet>
