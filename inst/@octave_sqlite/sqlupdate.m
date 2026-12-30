## Copyright (C) 2023 John Donoghue
##
## This file is part of Octave.
##
## Octave is free software; you can redistribute it and/or modify it
## under the terms of the GNU General Public License as published by
## the Free Software Foundation; either version 3 of the License, or (at
## your option) any later version.
##
## Octave is distributed in the hope that it will be useful, but
## WITHOUT ANY WARRANTY; without even the implied warranty of
## MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
## General Public License for more details.
##
## You should have received a copy of the GNU General Public License
## along with Octave; see the file COPYING.  If not, see
## <http://www.gnu.org/licenses/>.

## -*- texinfo -*-
## @deftypefn {} {} sqlupdate (@var{db}, @var{tablename}, @var{data}, @var{filter})
## @deftypefnx {} {} sqlupdate (@var{db}, @var{tablename}, @var{data}, @var{filter}, @var{propertyname}, @var{propertyvalue} @dots{})
## Update rows of data into a table.
##
## Update rows of data into a sqlite database table based on the input filter.
##
## @subsubheading Inputs
## @table @asis
## @item @var{db}
## Previously created octave_sqlite object
## @item @var{tablename}
## Name of table to write data to
## @item @var{data}
## Table containing data to write to the database. Variables names are expected to match the database.
## @item @var{filter}
## A Filter object  or cell array of filter objects used to determine which rows of the table to update.
## @item @var{propertyname}, @var{propertyvalue}
##  property name/value pairs where known properties are:
##  @table @asis
##  @item Catalog
##  An optional database catalog name.
##  @item Schema
##  An optional database schema name.
##  @end table
## @end table
##
## @subsubheading Outputs
## None
##
## @subsubheading Examples
## Create a database table and insert a row
## @example
## @code {
## # create sql connection
## db = sqlite("mytest.db", "create");
## # create table (if it does not exist) and then insert 2 rows
## t = table([1;2],['Name1';'Name2'], 'VariableNames', @{'Id','Name'@});
## # insert table data
## sqlwrite(db, "Test", t, 'ColumnType', @{'numeric', 'text'@});
## # make a filter to select what to update
## rf = rowfilter(@{'Id'@});
## rf = rf.Id > 1;
## # update name where Id > 1
## t = table(['Name3'], 'VariableNames', @{'Name'@});
## sqlupdate(db, "Test", t, rf);
## }
## @end example
##
## @seealso{sqlite, execute}
## @end deftypefn

function sqlupdate (db, tablename, data, filter, varargin)
  if nargin < 4
    print_usage();
  endif

  if mod (nargin, 2) != 0
   error ("sqlupdate: expected property name, value pairs");
  endif
  if !iscellstr (varargin (1:2:nargin-4))
    error ("sqlupdate: expected property names to be strings");
  endif
 
  if !ischar(tablename)
    error ("Expected tablename as a string");
  endif

  if isa(data, "table")
    data = table2struct(data);
  endif
  if ! isstruct(data)
    error ("Expected input data as a table or struct");
  endif

  for i = 1:2:nargin-4
    propname = tolower (varargin{i});
    propvalue = varargin{i+1};

    # currently not using the properties, but verify name at least
    if strcmp(propname, "schema") == false &&  strcmp(propname, "catalog") == false
      error ("sqlupdate: Unknown property name '%s'", propname);
    endif
  endfor

  cols = fieldnames(data)';
  row = data(1);

  sql = sprintf("UPDATE %s SET ", tablename);
  bind_data = {};
  for col=1:numel(cols)
    if col > 1
      sql = [sql "," ];
    endif
    v = row.(cols{col});
    if ! (isnumeric(v) || ischar(v) || islogical(v))
      error ("Insertion of %s data in column '%s' data is not supported", class(v), cols{col});
    endif
    if iscomplex(v)
      error ("Insertion of complex data in column '%s'  data is not supported", cols{col});
    elseif isa(v,"uint8")
      if !isvector(v) && !isempty(v)
        error ("Insertion of non vector uint8 data in column '%s' is not supported", cols{col});
      endif
    elseif !ischar(v)
      if numel(v) > 1
        error ("Insertion of non scalar data in column '%s' is not supported", cols{col});
      endif
      if issparse(v)
        v = full(v);
      endif
      if isfloat(v) && isfinite(v) && fix(v) == v
        # convert whole numbers to int64 if can
        if v < intmax("int64") && v >= intmin("int64")
          v = int64(v);
        endif
      endif
      if isa(v, "uint64") && v > intmax("int64")
        error ("uint64 data in column %s exceeds value %d and can not be stored",  cols{col}, intmax("int64"));
      endif
 
    elseif (size(v,1) > 1)
      error ("Insertion of multiline strings in column '%s' is not supported", cols{col});
    endif

    bind_data{end+1} = v;
 
    sql = [sql cols{col} " = ?"];
  endfor

  filter = sqlitedb.__rowfilter_to_str__(filter);

  sql = [sql " WHERE " filter];
 
  __sqlite_execute__(db, sql, bind_data);

endfunction

%!test
%! testfile = tempname;
%! t = struct("Id", {1;2},"Name", {'Name1';'Name2'});
%! unwind_protect
%!   db = sqlite(testfile, "create");
%!   sqlwrite(db, "Test", t);
%!   data = sqlread(db, 'Test', "DataReturnFormat", "struct");
%!   assert(size(data), [2 1]);
%!   assert({data(1).Id data(1).Name}, {1, 'Name1'}), 
%!   assert({data(2).Id data(2).Name}, {2, 'Name2'}), 
%!   t = struct("Name", {'Name3'});
%!   sqlupdate(db, "Test", t, "Id == 1");
%!   data = sqlread(db, 'Test', "DataReturnFormat", "struct");
%!   assert(size(data), [2 1]);
%!   assert({data(1).Id data(1).Name}, {1, 'Name3'}), 
%!   assert({data(2).Id data(2).Name}, {2, 'Name2'}), 
%!   close(db);
%!
%! unwind_protect_cleanup
%!   db = 0;
%!   
%!   if exist(testfile, "file")
%!     delete(testfile);
%!   endif
%! end_unwind_protect

%!testif ; exist("struct2table") <Needs datatypes package>
%! testfile = tempname;
%! t = table([1;2],['Name1';'Name2'], 'VariableNames', {'Id','Name'});
%! unwind_protect
%!   db = sqlite(testfile, "create");
%!   sqlwrite(db, "Test", t);
%!   data = sqlread(db, 'Test');
%!   assert(size(data), [2 2]);
%!   if iscell(data(1,:).Name)
%!     assert({data(1,:).Id data(1,:).Name{1}}, {1, 'Name1'}), 
%!     assert({data(2,:).Id data(2,:).Name{1}}, {2, 'Name2'}), 
%!   else
%!     assert({data(1,:).Id data(1,:).Name}, {1, 'Name1'}), 
%!     assert({data(2,:).Id data(2,:).Name}, {2, 'Name2'}), 
%!   endif
%!   t = table(['Name3'], 'VariableNames', {'Name'});
%!   rf = rowfilter("Id");
%!   rf = (rf.Id == 1);
%!   sqlupdate(db, "Test", t, rf);
%!   data = sqlread(db, 'Test');
%!   assert(size(data), [2 2]);
%!   if iscell(data(1,:).Name)
%!     assert({data(1,:).Id data(1,:).Name{1}}, {1, 'Name3'}), 
%!     assert({data(2,:).Id data(2,:).Name{1}}, {2, 'Name2'}), 
%!   else
%!     assert({data(1,:).Id data(1,:).Name}, {1, 'Name3'}), 
%!     assert({data(2,:).Id data(2,:).Name}, {2, 'Name2'}), 
%!   endif
%!
%!   close(db);
%! unwind_protect_cleanup
%!   db = 0;
%!   
%!   if exist(testfile, "file")
%!     delete(testfile);
%!   endif
%! end_unwind_protect
