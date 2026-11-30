return { update = function(dt) X = (X or 0) + dt end, draw = function() bs.draw(bs.mesh_cube(), {x = 0}) end }
