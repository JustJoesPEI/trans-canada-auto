class_name BeatLines
extends RefCounted
## The beat card's own words (BeatCard, said by Jobs for every job), for a
## job that doesn't say its own (docs/voice.md: menus and tutorials are
## plain and clear first, one dry line at most). A job's stops can say
## their own (title, holding, arrive, stamp, done_line), and so can its
## company (done_stamp, cancel_line).

const NEXT_HEAD := "Next stop"
const HOLDING := "Hold still a moment."
const WRONG_WAY_HEAD := "Not like that"
const ARRIVE_HEAD := "You're here"
const STOP_STAMP := "Done"
const DONE_STAMP := "Paid"
const CANCEL_HEAD := "Job cancelled"
const CANCEL_STAMP := "Cancelled"
const CANCEL_LINE := "No pay. Someone else will do it, eventually."
const QUICK := "Quick. There's a bonus in that."
const ON_TIME := "On time. Nobody's writing home about it."
const SLOW := "Slow. It came off the pay."
