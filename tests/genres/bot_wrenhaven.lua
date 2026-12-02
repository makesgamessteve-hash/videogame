-- A bot for Wrenhaven Letters: it reads every page with A (once to finish the typing, once to go on)
-- and at each choice moves the cursor with UP/DOWN to the option its plan likes, the way a reader would.
local bot = {}

-- the kind clerk: earns Hedda's and Mira's trust and brings the letter together with Hedda
bot.BEST = { "o_c1_promise", "o_c1_coffee", "o_c1_coach", "o_c1_kind", "o_c2_ledger", "o_c2_listen", "o_c2_ask",
             "o_c2_bridge", "o_c2_honest", "o_c3_ask", "o_c3_gentle", "o_c4_tell", "o_c4_jonah", "o_c4_tea",
             "o_c5_together" }
-- the careless clerk: jokes, pries the cabinet open, and locks the sack away again
bot.CARELESS = { "o_c1_joke", "o_c1_hurry", "o_c1_later", "o_c1_why", "o_c2_go", "o_c2_quiet", "o_c2_no",
                 "o_c2_sorry", "o_c2_lie", "o_c3_pry", "o_c3_harsh", "o_c4_hide", "o_c4_wait", "o_c4_leave",
                 "o_c5_back" }

function bot.new(plan)
  local want = {}
  for _, k in ipairs(plan or bot.BEST) do want[k] = true end
  return { t = 0, want = want, picked = {}, seen = {}, pages = 0 }
end
function bot.done(st, m) return m:global("state") == 4 end

function bot.buttons(st, m)
  local pad = { false, false, false, false, false, false, false, false, false }
  st.t = st.t + 1
  if st.t % 2 == 0 then return pad end
  local state = m:global("state")
  if state == 2 then
    local opts, goal = m:global("ch_txt"), 1
    for i, k in ipairs(opts) do
      st.seen[k] = true
      if st.want[k] then goal = i; break end
    end
    local sel = m:global("ch_sel") + 1
    if sel < goal then pad[4] = true
    elseif sel > goal then pad[3] = true
    else
      pad[5] = true
      st.picked[#st.picked + 1] = opts[goal]
    end
  elseif state == 3 then
    if m:global("card_t") > 22 then pad[5] = true end
  elseif state == 1 or state == 0 then
    if state == 1 and m:global("typed") >= m:global("total") then st.pages = st.pages + 1 end
    pad[5] = true
  end
  return pad
end

return bot
