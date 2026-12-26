---
layout: "default"
permalink: "/news/"
title: "Sqlite Toolkit - News"
pkg_name: "sqlite"
version: "0.1.5"
description: "Basic Octave implementation of sqlite toolkit"
navigation:
- id: "overview"
  name: "Overview"
  url: "/index"
- id: "Functions"
  name: "Function Reference"
  url: "/functions"
- id: "news"
  name: "News"
- id: "manual"
  name: "Manual"
  url: "/manual"
---
<pre>
Summary of important user-visible changes for sqlite 0.1.5:
-------------------------------------------------------------------

  ** Use datatypes table and rowfilter rather than dbtable, dbrowfilter

  ** add 'DataReturnFormat' property to sqlread, fetch

Summary of important user-visible changes for sqlite 0.1.4:
-------------------------------------------------------------------

  ** Octave 12+ compatibility updates

  ** Documentation updates

  ** Minor code changes for speed.

  ** Updates for Qt6 compatibility

Summary of important user-visible changes for sqlite 0.1.3:
-------------------------------------------------------------------

  ** Use compatibility paths to provide lightweight rowfilter and table types

  ** Documentation updates

  ** Update dbrowfilter to allow input of a table type

Summary of important user-visible changes for sqlite 0.1.2:
-------------------------------------------------------------------

  ** Documentation updates

  ** Update sqlfind to avild nested cells

  ** update sqlwrite to allow empty data

Summary of important user-visible changes for sqlite 0.1.1:
-------------------------------------------------------------------

  ** Documentation updates

  ** Enable extensions on open of database

  ** Update sql query for "'" not '"'


Summary of important user-visible changes for sqlite 0.1.0:
-------------------------------------------------------------------

  ** Development octave compatibility updates

  ** Documentation updates

  ** New functions:
     - @octave_sqlite/sqlfind

     - @octave_sqlite/sqlupdate

     - dbrowfilter class

  ** Function Changes:

     - dbtable: add better display of complex types

     - sqlread, fetch: add support for dbrowfilter

Summary of important user-visible changes for sqlite 0.0.3:
-------------------------------------------------------------------

  ** Development octave compatibility updates

  ** Function Changes:
     - dbtable.m: provide default for head and tail

Summary of important user-visible changes for sqlite 0.0.2:
-------------------------------------------------------------------

 ** Documentation updates

 ** New functions:
    - dbtable.writetable
    - readdbtable

Summary of important user-visible changes for sqlite 0.0.1:
-------------------------------------------------------------------

 ** Initial release

</pre>
