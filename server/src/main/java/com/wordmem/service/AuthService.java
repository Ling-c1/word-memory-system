package com.wordmem.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.wordmem.common.BizException;
import com.wordmem.dto.LoginDTO;
import com.wordmem.dto.RegisterDTO;
import com.wordmem.entity.DailyStudyLog;
import com.wordmem.entity.User;
import com.wordmem.entity.UserBookSetting;
import com.wordmem.entity.UserWordFavorite;
import com.wordmem.entity.UserWordNotebook;
import com.wordmem.entity.UserWordRecord;
import com.wordmem.mapper.DailyStudyLogMapper;
import com.wordmem.mapper.UserBookSettingMapper;
import com.wordmem.mapper.UserMapper;
import com.wordmem.mapper.UserWordFavoriteMapper;
import com.wordmem.mapper.UserWordNotebookMapper;
import com.wordmem.mapper.UserWordRecordMapper;
import com.wordmem.mapper.WordBookMapper;
import com.wordmem.mapper.WordMapper;
import com.wordmem.util.JwtUtil;
import com.wordmem.vo.LoginVO;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/**
 * 账号服务：注册、登录（密码 / 验证码）、修改密码
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class AuthService {

    private final UserMapper userMapper;
    private final WordBookMapper wordBookMapper;
    private final WordMapper wordMapper;
    private final UserWordRecordMapper recordMapper;
    private final UserBookSettingMapper settingMapper;
    private final UserWordFavoriteMapper favoriteMapper;
    private final UserWordNotebookMapper notebookMapper;
    private final DailyStudyLogMapper dailyLogMapper;
    private final PasswordEncoder passwordEncoder;
    private final JwtUtil jwtUtil;

    @Value("${word-memory.sms.dev-code:123456}")
    private String devCode;

    /** 开发环境验证码缓存（生产环境替换为 Redis + 短信服务） */
    private final Map<String, String> codeCache = new ConcurrentHashMap<>();

    /** 发送验证码（未接入短信服务时固定返回 dev-code） */
    public String sendCode(String phone) {
        if (!StringUtils.hasText(phone) || !phone.matches("^1[3-9]\\d{9}$")) {
            throw new BizException("手机号格式不正确");
        }
        codeCache.put(phone, devCode);
        log.info("[模拟短信] 向 {} 发送验证码：{}", phone, devCode);
        return devCode;
    }

    /** 注册 */
    public LoginVO register(RegisterDTO dto) {
        if (!devCode.equals(dto.getCode())) {
            throw new BizException("验证码错误");
        }
        Long exist = userMapper.selectCount(new LambdaQueryWrapper<User>().eq(User::getPhone, dto.getPhone()));
        if (exist != null && exist > 0) {
            throw new BizException("该手机号已注册，请直接登录");
        }
        User user = new User();
        user.setPhone(dto.getPhone());
        user.setUsername(dto.getPhone());
        user.setPassword(passwordEncoder.encode(dto.getPassword()));
        user.setNickname(StringUtils.hasText(dto.getNickname()) ? dto.getNickname() : "学员" + dto.getPhone().substring(7));
        user.setRole("USER");
        user.setStatus(1);
        userMapper.insert(user);
        return buildLoginVO(user);
    }

    /** App 端登录：普通用户（管理员也可登录 App） */
    public LoginVO login(LoginDTO dto) {
        User user = findByAccount(dto.getAccount());
        verify(dto, user);
        return buildLoginVO(user);
    }

    /** 管理后台登录：只允许 ADMIN */
    public LoginVO adminLogin(LoginDTO dto) {
        User user = findByAccount(dto.getAccount());
        verify(dto, user);
        if (!"ADMIN".equals(user.getRole())) {
            throw new BizException(403, "该账号不是管理员，无法登录后台");
        }
        return buildLoginVO(user);
    }

    /** 修改密码 */
    public void changePassword(Long userId, String oldPassword, String newPassword) {
        User user = userMapper.selectById(userId);
        if (user == null) {
            throw new BizException("用户不存在");
        }
        if (!passwordEncoder.matches(oldPassword, user.getPassword())) {
            throw new BizException("原密码不正确");
        }
        if (newPassword == null || newPassword.length() < 6) {
            throw new BizException("新密码至少 6 位");
        }
        User update = new User();
        update.setId(userId);
        update.setPassword(passwordEncoder.encode(newPassword));
        userMapper.updateById(update);
    }

    /**
     * 注销账号：删除该用户的全部业务数据（应用商店上架强制要求提供账号注销能力）
     * 与第三方无关，这里一次性物理删除，注销后手机号可重新注册
     */
    @Transactional(rollbackFor = Exception.class)
    public void deleteAccount(Long userId, String password) {
        User user = userMapper.selectById(userId);
        if (user == null) {
            throw new BizException(401, "用户不存在或已注销");
        }
        if ("ADMIN".equals(user.getRole())) {
            throw new BizException("管理员账号不支持自助注销");
        }
        if (StringUtils.hasText(user.getPassword())
                && !passwordEncoder.matches(password == null ? "" : password, user.getPassword())) {
            throw new BizException("密码不正确，无法注销账号");
        }

        // 1. 该用户私有词本里的单词与词本本身
        //    注意：word_book.deleted 带 @TableLogic，普通 delete 只会标记删除，这里必须物理删除
        int words = wordMapper.physicalDeleteByUserId(userId);
        int books = wordBookMapper.physicalDeleteByUserId(userId);
        log.info("注销清除词本 {} 个、单词 {} 条", books, words);

        // 2. 学习记录、设置、收藏、每日日志
        recordMapper.delete(new LambdaQueryWrapper<UserWordRecord>().eq(UserWordRecord::getUserId, userId));
        settingMapper.delete(new LambdaQueryWrapper<UserBookSetting>().eq(UserBookSetting::getUserId, userId));
        favoriteMapper.delete(new LambdaQueryWrapper<UserWordFavorite>().eq(UserWordFavorite::getUserId, userId));
        // 【生词本模块】注销时一并清除生词本，避免残留孤儿数据
        notebookMapper.delete(new LambdaQueryWrapper<UserWordNotebook>().eq(UserWordNotebook::getUserId, userId));
        dailyLogMapper.delete(new LambdaQueryWrapper<DailyStudyLog>().eq(DailyStudyLog::getUserId, userId));

        // 3. 账号本体
        userMapper.deleteById(userId);
        log.info("用户 {} 已注销，相关数据已物理删除", userId);
    }

    private User findByAccount(String account) {        if (!StringUtils.hasText(account)) {
            throw new BizException("请输入账号");
        }
        User user = userMapper.selectOne(new LambdaQueryWrapper<User>()
                .eq(User::getPhone, account).or().eq(User::getUsername, account).last("LIMIT 1"));
        if (user == null) {
            throw new BizException("账号不存在");
        }
        return user;
    }

    private void verify(LoginDTO dto, User user) {
        if (user.getStatus() != null && user.getStatus() == 0) {
            throw new BizException(403, "账号已被禁用，请联系管理员");
        }
        if ("code".equalsIgnoreCase(dto.getType())) {
            if (!devCode.equals(dto.getCode())) {
                throw new BizException("验证码错误");
            }
        } else {
            if (!StringUtils.hasText(dto.getPassword())
                    || !passwordEncoder.matches(dto.getPassword(), user.getPassword())) {
                throw new BizException("账号或密码错误");
            }
        }
    }

    private LoginVO buildLoginVO(User user) {
        String token = jwtUtil.createToken(user.getId(), user.getRole());
        return new LoginVO(token, user.getId(), user.getPhone(), user.getNickname(), user.getAvatar(), user.getRole());
    }
}
