-- Bai 3

use social_network;

-- thêm cột following_count nếu chưa có
set @db = database();

set @sql1 = (
  select if(
    exists(
      select 1
      from information_schema.columns
      where table_schema = @db
        and table_name = 'users'
        and column_name = 'following_count'
    ),
    'select 1;',
    'alter table users add column following_count int default 0;'
  )
);
prepare s1 from @sql1;
execute s1;
deallocate prepare s1;

-- thêm cột followers_count nếu chưa có
set @sql2 = (
  select if(
    exists(
      select 1
      from information_schema.columns
      where table_schema = @db
        and table_name = 'users'
        and column_name = 'followers_count'
    ),
    'select 1;',
    'alter table users add column followers_count int default 0;'
  )
);
prepare s2 from @sql2;
execute s2;
deallocate prepare s2;

drop table if exists followers;
create table followers (
  follower_id int not null,
  followed_id int not null,
  primary key (follower_id, followed_id),
  foreign key (follower_id) references users(user_id),
  foreign key (followed_id) references users(user_id)
);

drop table if exists follow_log;
create table follow_log (
  log_id int primary key auto_increment,
  follower_id int,
  followed_id int,
  reason varchar(200),
  created_at datetime default current_timestamp
);

delimiter //

drop procedure if exists sp_follow_user//
create procedure sp_follow_user(
  in p_follower_id int,
  in p_followed_id int
)
begin
  declare v_follower_exists int default 0;
  declare v_followed_exists int default 0;
  declare v_already int default 0;

  declare exit handler for sqlexception
  begin
    rollback;
    insert into follow_log(follower_id, followed_id, reason)
    values (p_follower_id, p_followed_id, 'sql error');
  end;

  start transaction;

  if p_follower_id is null or p_followed_id is null or p_follower_id = p_followed_id then
    insert into follow_log(follower_id, followed_id, reason)
    values (p_follower_id, p_followed_id, 'invalid or self follow');
    rollback;
  else
    select count(*) into v_follower_exists from users where user_id = p_follower_id;
    select count(*) into v_followed_exists from users where user_id = p_followed_id;

    if v_follower_exists = 0 or v_followed_exists = 0 then
      insert into follow_log(follower_id, followed_id, reason)
      values (p_follower_id, p_followed_id, 'user not found');
      rollback;
    else
      select count(*) into v_already
      from followers
      where follower_id = p_follower_id and followed_id = p_followed_id
      for update;

      if v_already > 0 then
        insert into follow_log(follower_id, followed_id, reason)
        values (p_follower_id, p_followed_id, 'already followed');
        rollback;
      else
        insert into followers (follower_id, followed_id)
        values (p_follower_id, p_followed_id);

        update users
        set following_count = following_count + 1
        where user_id = p_follower_id;

        update users
        set followers_count = followers_count + 1
        where user_id = p_followed_id;

        commit;
      end if;
    end if;
  end if;
end//

delimiter ;

-- test ok
call sp_follow_user(1, 2);

-- test lỗi: follow lại
call sp_follow_user(1, 2);

-- test lỗi: tự follow
call sp_follow_user(1, 1);

-- test lỗi: user không tồn tại
call sp_follow_user(1, 999);

select * from followers;
select user_id, username, following_count, followers_count from users;
select * from follow_log order by log_id desc;
