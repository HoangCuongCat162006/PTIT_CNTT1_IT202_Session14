-- Bai5

use social_network;

-- thêm cột posts_count nếu chưa có (tương thích mysql cũ)
set @db = database();
set @sql_pc = (
  select if(
    exists(
      select 1
      from information_schema.columns
      where table_schema = @db
        and table_name = 'users'
        and column_name = 'posts_count'
    ),
    'select 1;',
    'alter table users add column posts_count int default 0;'
  )
);
prepare s_pc from @sql_pc;
execute s_pc;
deallocate prepare s_pc;

-- bảng log xóa bài
drop table if exists delete_log;
create table delete_log (
  log_id int primary key auto_increment,
  post_id int not null,
  deleted_by int not null,
  deleted_at datetime default current_timestamp
);

delimiter //

drop procedure if exists sp_delete_post//
create procedure sp_delete_post(
  in p_post_id int,
  in p_user_id int
)
begin
  declare v_owner int;
  declare v_deleted int default 0;

  declare exit handler for sqlexception
  begin
    rollback;
  end;

  start transaction;

  -- kiểm tra bài viết tồn tại và đúng chủ (khóa dòng)
  select user_id into v_owner
  from posts
  where post_id = p_post_id
  for update;

  if v_owner is null then
    rollback;

  elseif v_owner <> p_user_id then
    rollback;

  else
    -- xóa dữ liệu liên quan
    delete from likes where post_id = p_post_id;
    delete from comments where post_id = p_post_id;

    delete from posts where post_id = p_post_id;
    set v_deleted = row_count();

    if v_deleted = 0 then
      rollback;
    else
      -- giảm số bài của chủ bài
      update users
      set posts_count = case when posts_count > 0 then posts_count - 1 else 0 end
      where user_id = p_user_id;

      insert into delete_log(post_id, deleted_by)
      values (p_post_id, p_user_id);

      commit;
    end if;
  end if;
end//

delimiter ;

-- test
call sp_delete_post(1, 1);
call sp_delete_post(2, 1);

select * from delete_log order by log_id desc;
select user_id, username, posts_count from users;
