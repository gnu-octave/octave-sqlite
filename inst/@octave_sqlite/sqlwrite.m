## Copyright (C) 2022 John Donoghue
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
## @deftypefn {} {} sqlwrite (@var{db}, @var{tablename}, @var{data})
## @deftypefnx {} {} sqlwrite (@var{db}, @var{tablename}, @var{data}, @var{columntypes})
## @deftypefnx {} {} sqlwrite (@var{db}, @var{tablename}, @var{data}, @var{propertyname}, @var{propertyvalue} @dots{})
## Insert rows of data into a table.
##
## Insert rows of data into a sqlite database table.
## If the table does not exist it will be created, using the ColumnType property if available
## otherwise, the type of input data will be used to determine field types.
##
## @subsubheading Inputs
## @table @asis
## @item @var{db}
## Previously created octave_sqlite object
## @item @var{tablename}
## Name of table to write data to
## @item @var{data}
## Table containing data to write to the database. Variables names are expected to match the database.
## @item @var{columntypes}
## Optional cell array of same size as data used if table must be created. The column types may also
## be passed in using the @var{propertyname}, @var{propertyvalue} syntax.
## @item @var{propertyname}, @var{propertyvalue}
##  property name/value pairs where known properties are:
##  @table @asis
##  @item ColumnType
##  Optional cell array of same size as the data that may be used
##  if the table is created as part of the write operation.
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
## }
## @end example
##
## @seealso{sqlite, execute}
## @end deftypefn

function sqlwrite (db, tablename, data, varargin)
  if nargin < 3 || nargin > 5
    print_usage();
  endif
  if !ischar(tablename)
    error ("Expected tablename as a string");
  endif

  coltypes = {};
  if nargin == 5
    # "ColumnType", value
    if !ischar(varargin{1}) || !strcmp(varargin{1}, "ColumnType")
      error ("Expected optional property as 'ColumnType'");
    endif
    coltypes = varargin{2};  
  elseif nargin == 4
    coltypes = varargin{1};  
  endif

  if isa(data, "table")
    data = table2struct(data);
  endif
  if ! isstruct(data)
    error ("Expected input data as a table or struct");
  endif

  cols = fieldnames(data)';
  if !isempty(coltypes)
    if !iscellstr(coltypes)
      error ("Expected ColumnType to be a cell string");
    endif

    if size(coltypes) != size(cols)
      error ("Expected ColumnType to match data column count size");
    endif
  endif

  sql = sprintf ('INSERT INTO %s (', tablename);
  values = "";
  bind_data = {};
  for col=1:numel(cols)
    if col > 1
      sql = [sql "," ];
      values = [values ","];
    endif
    sql = [sql cols{col}];
    values = [values "?"];
  endfor
  sql = [sql ") VALUES \n(" values ")"];

  # try to check validity of data
  for idx = 1:length(data)
    row = data(idx);
    for col=1:numel(cols)
      v = row.(cols{col});
      if ! (isnumeric(v) || ischar(v) || islogical(v))
        error ("Insertion of %s data in column '%s' data is not supported", class(v), cols{col});
      endif
      if iscomplex(v)
        error ("Insertion of complex data in column '%s' data is not supported", cols{col});
      elseif isa(v,"uint8")
        if !isvector(v) && !isempty(v)
          error ("Insertion of non vector uint8 data in column '%s' is not supported", cols{col});
        endif
      elseif !ischar(v)
        if numel(v) > 1
          error ("Insertion of non scalar data in column '%s' is not supported", cols{col});
        endif
      elseif (size(v,1) > 1)
        error ("Insertion of multiline strings in column '%s' is not supported", cols{col});
      endif
    endfor
  endfor

  # table exists ?
  table_exists = !isempty(fetch(db, sprintf("SELECT name FROM sqlite_master WHERE type='table' AND name='%s';", tablename)));

  __sqlite_execute__(db, "SAVEPOINT start_insert");
  try

    # create table if we need to ?
     if ! table_exists
       if isempty(coltypes)
         coltypes = {};
         # currently assign all columns to numeric if not specified as it will
         # handle all types of data
         for col=1:numel(cols)
           coltypes{end+1} = "numeric";
         endfor
       endif
       tsql = sprintf("CREATE TABLE %s (", tablename);
       for idx=1:numel(coltypes)
         if idx > 1
           tsql = [tsql ", "];
         endif
         tsql = [tsql sprintf("%s %s", cols{idx}, coltypes{idx})];
       endfor 
       tsql = [tsql ")"];

       __sqlite_execute__(db, tsql);
     endif

     if ! isempty(data)
       for idx = 1:length(data)
         row = data(idx);
         bind_data = {};
         for col=1:numel(cols)
           v = row.(cols{col});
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
           bind_data{end+1} = v;
         endfor
         __sqlite_execute__(db, sql, bind_data);
       endfor
     endif
     __sqlite_execute__(db, "RELEASE start_insert");
   catch err
     # error occured so try roll back, ignoring errors
     try
       __sqlite_execute__(db, "ROLLBACK TO start_insert");
     catch
       # do nothing
     end_try_catch
     try
       __sqlite_execute__(db, "RELEASE start_insert");
     catch
       # do nothing
     end_try_catch

     rethrow (err);
   end_try_catch

endfunction

%!test
%! testfile = tempname;
%! t = struct("Name", {'Name1';'Name2'});
%! unwind_protect
%!   db = sqlite(testfile, "create");
%!   execute(db, 'CREATE TABLE Test (Id INTEGER PRIMARY KEY AUTOINCREMENT, Name TEXT)');
%!   data = sqlread(db, 'Test');
%!   if isstruct(data)
%!     assert([size(data,1) numel(fieldnames(data))], [0 2]);
%!   else
%!     assert(size(data), [0 2]);
%!   endif
%!   sqlwrite(db, "Test", t);
%!   data = sqlread(db, 'Test');
%!   if isstruct(data)
%!     assert([size(data,1), numel(fieldnames(data))], [2 2]);
%!   else
%!     assert(size(data), [2 2]);
%!   endif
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
%! t = table(['Name1';'Name2'], 'VariableNames', {'Name'});
%! unwind_protect
%!   db = sqlite(testfile, "create");
%!   execute(db, 'CREATE TABLE Test (Id INTEGER PRIMARY KEY AUTOINCREMENT, Name TEXT)');
%!   data = sqlread(db, 'Test');
%!   data = sqlread(db, 'Test');
%!   assert(size(data), [0 2]);
%!   sqlwrite(db, "Test", t);
%!   data = sqlread(db, 'Test');
%!   assert(size(data), [2 2]);
%!   close(db);
%!
%! unwind_protect_cleanup
%!   db = 0;
%!   
%!   if exist(testfile, "file")
%!     delete(testfile);
%!   endif
%! end_unwind_protect

%!test
%! testfile = tempname;
%! t = struct("Id", {1;2}, "Name", {'Name1';'Name2'});
%! unwind_protect
%!   db = sqlite(testfile, "create");
%!   sqlwrite(db, "Test", t, 'ColumnType', {'numeric', 'text'});
%!   data = sqlread(db, 'Test');
%!   if isstruct(data)
%!     assert([size(data,1) numel(fieldnames(data))], [2 2]);
%!   else
%!     assert(size(data), [2 2]);
%!   endif
%!   sqlwrite(db, "Test", t);
%!   data = sqlread(db, 'Test');
%!   if isstruct(data)
%!     assert([size(data,1) numel(fieldnames(data))], [4 2]);
%!   else
%!     assert(size(data), [4 2]);
%!   endif
%!
%!   close(db);
%!
%! unwind_protect_cleanup
%!   db = 0;
%!   
%!   if exist(testfile, "file")
%!     delete(testfile);
%!   endif
%! end_unwind_protect

%!test
%! testfile = tempname;
%! t = struct("Id", {1;2}, "Name", {'Name1';'Name2'});
%! unwind_protect
%!   db = sqlite(testfile, "create");
%!   sqlwrite(db, "Test", t);
%!   data = sqlread(db, 'Test');
%!   if isstruct(data)
%!     assert([size(data,1) numel(fieldnames(data))], [2 2]);
%!   else
%!     assert(size(data), [2 2]);
%!   endif
%!   close(db);
%!
%! unwind_protect_cleanup
%!   db = 0;
%!   
%!   if exist(testfile, "file")
%!     delete(testfile);
%!   endif
%! end_unwind_protect

%!test
%! testfile = tempname;
%! t = struct("Id", {}, "Name", {});
%! unwind_protect
%!   db = sqlite(testfile, "create");
%!   sqlwrite(db, "Test", t);
%!   data = sqlread(db, 'Test');
%!   if isstruct(data)
%!     assert([size(data,1) numel(fieldnames(data))], [0 2]);
%!   else
%!     assert(size(data), [0 2]);
%!   endif
%!   close(db);
%!
%! unwind_protect_cleanup
%!   db = 0;
%!   
%!   if exist(testfile, "file")
%!     delete(testfile);
%!   endif
%! end_unwind_protect

%!test
%! # check precision of doubles isnt getting rid of digits, and other data types
%! testfile = tempname;
%! unwind_protect
%!   db = sqlite(testfile, "create");
%!   execute(db, "CREATE TABLE Test (Id INTEGER, Value, Name TEXT, Flag INTEGER)")
%!   t = struct("Id", {int8(1); int64(2); 3}, "Value", {pi; 17.0000001; Inf}, 'Name', {"Pi value"; "Value with a '"; ""}, "Flag", {true; false; NaN});
%!   sqlwrite(db, "Test", t);
%!   data = sqlread(db, 'Test', "DataReturnFormat", "struct");
%!   assert(isstruct(data));
%!   assert(size(data), [3 1]);
%!   assert(data(1).Id, 1);
%!   assert(data(1).Value, pi, 10*eps);
%!   assert(data(1).Name, "Pi value");
%!   assert(data(1).Flag, 1);
%!   assert(data(2).Id, 2);
%!   assert(data(2).Value, 17.0000001, 10*eps);
%!   assert(data(2).Name, "Value with a '");
%!   assert(data(2).Flag, 0);
%!   assert(data(3).Id, 3);
%!   assert(data(3).Value, Inf, 10*eps);
%!   assert(data(3).Name, "");
%!   assert(data(3).Flag, []);
%!   # some that should work with some conversions occuring
%!   sqlwrite (db, "Test", struct ("Id", 4, "Name", ["ab", char(0), "cd"]))
%!   data1 = sqlread(db, 'Test', "DataReturnFormat", "struct")(4);
%!   assert(data1.Id, 4);
%!   assert(data1.Value, []);
%!   # since name has null, stored as uint8 data
%!   assert(isa(data1.Name, "uint8"));
%!   sqlwrite (db, "Test", struct ("Id", 5, "Value", int32 (5), "Name", int32 (5)))
%!   data2 = sqlread(db, 'Test', "DataReturnFormat", "struct")(5);
%!   assert(data2.Id, 5);
%!   assert(data2.Value, 5);
%!   assert(data2.Name, "5");
%!   sqlwrite (db, "Test", struct ("Id", 6, "Value", 6, "Name", 6))
%!   data3 = sqlread(db, 'Test', "DataReturnFormat", "struct")(6);
%!   assert(data3.Id, 6);
%!   assert(data3.Value, 6);
%!   assert(data3.Name, "6");
%!   sqlwrite (db, "Test", struct ("Id", 7, "Value", sparse(5)))
%!   data4 = sqlread(db, 'Test', "DataReturnFormat", "struct")(7);
%!   assert(data4.Id, 7);
%!   assert(data4.Value, 5);
%!   assert(data4.Name, []);
%!   # some ones that should fail
%!   data5 = sqlread(db, 'Test', "DataReturnFormat", "struct");
%!   assert(size(data5), [7 1]);
%!   fail('sqlwrite (db, "Test", struct ("Id", 8, "Value", uint64(intmax("int64"))+1))', "int64 data in column Value exceeds value")
%!   fail('sqlwrite (db, "Test", struct ("Id", 8, "Value", [1 2 3]))', "Insertion of non scalar data in column")
%!   fail('sqlwrite (db, "Test", struct ("Id", 8, "Value", 1+2i))', "Insertion of complex data in column")
%!   fail('sqlwrite (db, "Test", struct ("Id", 8, "Value", @strcmp))', "Insertion of function_handle data in column")
%!   # one good, one bad
%!   fail('sqlwrite (db, "Test", struct ("Id", {8;9}, "Value", {6;@strcmp}))', "Insertion of function_handle data in column");
%!   # no extra data was ever written
%!   data5 = sqlread(db, 'Test', "DataReturnFormat", "struct");
%!   assert(size(data5), [7 1]);
%!   # also to new table ?
%!   fail('sqlwrite (db, "Test1", struct ("Id", {8;9}, "Value", {6;@strcmp}))', "Insertion of function_handle data in column");
%!   # no extra data was ever written
%!   fail('sqlread(db, "Test1", "DataReturnFormat", "struct")', "no such table: Test1")
%!   
%!   close(db);
%! unwind_protect_cleanup
%!   db = 0;
%!   
%!   if exist(testfile, "file")
%!     delete(testfile);
%!   endif
%! end_unwind_protect
