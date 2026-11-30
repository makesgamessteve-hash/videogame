# Fresh save folder for the gallery check: every gallery cart waits in user/imports.
file(REMOVE_RECURSE ${DST})
file(COPY ${SRC}/ DESTINATION ${DST}/user/imports FILES_MATCHING PATTERN "*.kitecart")
