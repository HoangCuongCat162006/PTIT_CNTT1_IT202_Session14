-- Bai 6

use social_network;

-- thêm cột friends_count nếu chưa có
set @db = database();
set @sql_fc = (
  select if(
    exists(
      select 1
      from information_schema.columns
      where table_schema = @db
        and table_name = 'users'
        and column_name = 'friends_count'
    ),
    'select 1;',
    'alter table users add column friends_count int default 0;'
  )
);
prepare s_fc from @sql_fc;
execute s_fc;
deallocate prepare s_fc;

drop table if exists friends;
drop table if exists friend_requests;

create table friend_requests (
  request_id int primary key auto_increment,
  from_user_id int not null,
  to_user_id int not null,
  status enum('pending','accepted','rejected') default 'pending',
  created_at datetime default current_timestamp,
  foreign key (from_user_id) references users(user_id),
  foreign key (to_user_id) references users(user_id)
);

create table friends (
  user_id int not null,
  friend_id int not null,
  primary key (user_id, friend_id),
  foreign key (user_id) references users(user_id),
  foreign key (friend_id) references users(user_id)
);

delimiter //

drop procedure if exists sp_accept_friend_request//
create procedure sp_accept_friend_request(
  in p_request_id int,
  in p_to_user_id int
)
begin
  declare v_from int;
  declare v_to int;
  declare v_status varchar(20);
  declare v_exist int default 0;

  declare exit handler for sqlexception
  begin
    rollback;
  end;

  set transaction isolation level repeatable read;
  start transaction;

  -- khóa request để tránh 2 session accept cùng lúc
  select from_user_id, to_user_id, status
    into v_from, v_to, v_status
  from friend_requests
  where request_id = p_request_id
  for update;

  if v_from is null then
    rollback;

  elseif v_to <> p_to_user_id then
    rollback;

  elseif v_status <> 'pending' then
    rollback;

  else
    -- kiểm tra đã là bạn chưa (khóa dòng nếu có)
    select count(*) into v_exist
    from friends
    where user_id = v_from and friend_id = v_to
    for update;

    if v_exist > 0 then
      rollback;
    else
      -- thêm quan hệ 2 chiều
      insert into friends(user_id, friend_id) values (v_from, v_to);
      insert into friends(user_id, friend_id) values (v_to, v_from);

      -- tăng số bạn của 2 người
      update users set friends_count = friends_count + 1 where user_id = v_from;
      update users set friends_count = friends_count + 1 where user_id = v_to;

      -- cập nhật trạng thái request
      update friend_requests
      set status = 'accepted'
      where request_id = p_request_id;

      commit;
    end if;
  end if;
end//

delimiter ;

-- dữ liệu test
insert into friend_requests(from_user_id, to_user_id) values (1, 2);

-- test ok (user 2 chấp nhận)
call sp_accept_friend_request(1, 2);

-- test lỗi: chấp nhận lại lần nữa
call sp_accept_friend_request(1, 2);

select * from friend_requests;
select * from friends order by user_id, friend_id;
select user_id, username, friends_count from users order by user_id;

-- mô phỏng 2 session
-- session 1:
-- set autocommit = 0;
-- call sp_accept_friend_request(1, 2);

-- session 2 (chạy gần như cùng lúc):
-- call sp_accept_friend_request(1, 2);
