## Copyright (C) 2026 John Donoghue <john.donoghue@ieee.org>
##
## This program is free software: you can redistribute it and/or modify it
## under the terms of the GNU General Public License as published by
## the Free Software Foundation, either version 3 of the License, or
## (at your option) any later version.
##
## This program is distributed in the hope that it will be useful, but
## WITHOUT ANY WARRANTY; without even the implied warranty of
## MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
## GNU General Public License for more details.
##
## You should have received a copy of the GNU General Public License
## along with this program.  If not, see
## <https://www.gnu.org/licenses/>.

# internal row filter to string row filter conversion
function s = __rowfilter_to_str__(rf)
  s = "";
  if isa(rf, "dbrowfilter")
    if !isempty(rf)
      s = char(rf);
    endif
  elseif isa(rf, "mysqldb.rowfilter") 
    if !isempty(rf)
      s = char(rf);
    endif
  elseif isa(rf, "rowfilter")
    if ismethod (rf, "expressionTree")
      tree = expressionTree(rf);
      if !isempty(tree)
        s = __rowfilter_tree_to_str__(tree);
      endif
    else
      warning ("sqlite:no-datatypes", "rowfilter doest have an expressionTree function - an old function? - rowfilter is being ignored")
      s = "";
    endif
  elseif ischar(rf)
    s = rf;
  else
    error ("Expected RowFilter to be a rowfilter class");
  endif
endfunction

function s = to_op(s, v="")
  if strcmp(s, "&")
    s = "AND";
  elseif strcmp(s, "|")
    s = "OR";
  elseif strcmp(s, "==")
    s = "=";
    if isnumeric(v) && isempty(v)
      s = "IS";
    endif
  elseif strcmp(s, "!=")
    s = "<>";
    if isnumeric(v) && isempty(v)
      s = "IS NOT";
    endif
  elseif strcmp(s, "!")
    s = "NOT";
  endif
  s = [" " s " "];
endfunction

function s = __rowfilter_tree_to_str__(st)
  s = "";
  if isstruct(st)
    if strcmp(st.type, "!")
      s = [s "NOT (" __rowfilter_tree_to_str__(st.left) ")"];
    else
      if strcmp(st.type, "&") || strcmp(st.type, "|")
        s = [s "("];
      endif
      if isstruct(st.left)
        s = [s sprintf("%s %s %s", __rowfilter_tree_to_str__(st.left), to_op(st.type, st.right), __rowfilter_tree_to_str__(st.right))];
      else
        s = [s sprintf("%s %s %s", st.left, to_op(st.type, st.right), __rowfilter_tree_to_str__(st.right))];
      endif
      if strcmp(st.type, "&") || strcmp(st.type, "|")
        s = [s ")"];
      endif
    endif
  else
    #s = sprintf("%s", st);
    if (ischar (st))
      s = sprintf ("'%s'", st);
    elseif (isnumeric (st) && isempty (st))
     s = "[]";
    elseif (isnumeric (st) && isscalar (st))
      s = num2str (st);
    elseif (islogical (st) && isscalar (st))
      s = mat2str (st);
    else
      # shouldnt ever get here ?
      s = sprintf ("<%s>", class (st));
    endif
  endif

endfunction

%!test
%! # no test in private function
