function scr_player_move_attack_swing()
{
	if (attack_swing)
	{
		asylum_juni_set_state("attack");
		asylum_juni_speed = 0.5;
		
		if (asylum_juni_frame > asylum_juni_frame_count(asylum_juni_state) - 1)
		{
			attack_swing = false;
		}
	}
}