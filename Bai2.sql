-- Bai2

use social_network;

-- thêm cột likes_count nếu chưa có (cách an toàn cho mọi mysql)
set @col_exists = (
  select count(*)
  from information_schema.columns
  where table_schema = database()
    and table_name = 'posts'
    and column_name = 'likes_count'
);

set @sql = if(@col_exists = 0,
  'alter table posts add column likes_count int not null default 0',
  'select "likes_count already exists"'
);

prepare stmt from @sql;
execute stmt;
deallocate prepare stmt;

drop table if exists likes;

create table likes (
  like_id int primary key auto_increment,
  post_id int not null,
  user_id int not null,
  unique key unique_like (post_id, user_id),
  foreign key (post_id) references posts(post_id),
  foreign key (user_id) references users(user_id)
);

delimiter //

drop procedure if exists sp_like//
create procedure sp_like(
  in p_post_id int,
  in p_user_id int
)
begin
  declare v_post_check int;

  declare exit handler for sqlexception
  begin
    rollback;
  end;

  start transaction;

  select post_id into v_post_check
  from posts
  where post_id = p_post_id
  for update;

  if v_post_check is null then
    rollback;
  else
    insert into likes (post_id, user_id)
    values (p_post_id, p_user_id);

    update posts
    set likes_count = likes_count + 1
    where post_id = p_post_id;

    if row_count() = 0 then
      rollback;
    else
      commit;
    end if;
  end if;
end//

delimiter ;

-- test
call sp_like(1, 1);
call sp_like(1, 1);

select * from likes;
select post_id, likes_count from posts where post_id = 1;
