# xel_streetwear

The pictures of the [clothes of the street people](xel_character.md#clothes-of-the-street-people) on the character screen and in the
clothes shops. They only serve with `street = true` in `xel_character`; with `false`, leave this resource out.

`xel_character` has no room left for them: what one resource may send to the players is limited. Its screen asks for them here, one
part at a time, when somebody looks at it.

It has no settings and no commands. Without it the clothes can be chosen all the same: the screen shows an icon in the place of
each picture. So it does for the few that have none.

## The files

`pictures/` has one file for each part, for men (`m_`) and women (`f_`): a sheet of pictures (AVIF, written as text), ten in a row, in
the order of the lines of `street_m.luau` and `street_f.luau`, or of `street` in `gear.luau`, in `xel_character`. A sheet with another
number of pictures than there are clothes isn't used. `gaps` are the places on it without a picture, from 0.
