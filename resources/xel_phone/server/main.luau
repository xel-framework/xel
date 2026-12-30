-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Last: every file has said which tables it needs.

XEL.thread(function()
	for _, sql in Phone.tables do
		if not Phone.store.run(sql) then
			return print("the phone's contacts, messages and photos wait for a restart: the database can't be made")
		end
	end
	Phone.startPhotos()
	Phone.oldMessages()
	Phone.oldNotices()
	Phone.open()
end)
